#ifdef _WIN32
#include "WindowsHID.h"
#include <windows.h>
#include <cfgmgr32.h>
#include <hidsdi.h>
#include <setupapi.h>
#include <stdlib.h>
#include <wchar.h>

int viper_cancelled(void);
struct ViperHID { HANDLE file; };
enum { reportSize = 91 };

static int failure(DWORD code) {
    switch (code) {
        case ERROR_ACCESS_DENIED: return VIPER_DENIED;
        case ERROR_SHARING_VIOLATION:
        case ERROR_LOCK_VIOLATION:
        case ERROR_BUSY: return VIPER_BUSY;
        default: return VIPER_FAILED;
    }
}

static int matchesParent(const WCHAR *id, USHORT vendor, USHORT product, BYTE number) {
    WCHAR prefix[40];
    int n = swprintf(prefix, 40, L"USB\\VID_%04X&PID_%04X&MI_%02X\\", vendor, product, number);
    return n > 0 && !_wcsnicmp(id, prefix, n) && id[n] != 0;
}

// MI_03 is a feature-only Consumer Control collection on the V4 Pro.
// Its one vendor value describes the complete unnumbered payload.
static int supportsReport(const HIDP_CAPS *caps, const HIDP_VALUE_CAPS *value) {
    return caps->UsagePage == 0x0C && caps->Usage == 1 &&
           !caps->InputReportByteLength && !caps->OutputReportByteLength &&
           caps->FeatureReportByteLength == reportSize && !caps->NumberFeatureButtonCaps &&
           caps->NumberFeatureValueCaps == 1 && value->ReportID == 0 &&
           value->UsagePage == 0xFF00 && !value->IsRange && value->NotRange.Usage == 2 &&
           value->BitSize == 8 && value->ReportCount == reportSize - 1;
}

static int inspect(HANDLE file, USHORT vendor, USHORT product) {
    HIDD_ATTRIBUTES attributes = {.Size = sizeof(attributes)};
    if (!HidD_GetAttributes(file, &attributes)) return failure(GetLastError());
    if (attributes.VendorID != vendor || attributes.ProductID != product) return VIPER_ABSENT;

    PHIDP_PREPARSED_DATA data;
    if (!HidD_GetPreparsedData(file, &data)) return failure(GetLastError());
    HIDP_CAPS caps;
    HIDP_VALUE_CAPS value;
    USHORT count = 1;
    int status = VIPER_FAILED;
    if (HidP_GetCaps(data, &caps) == HIDP_STATUS_SUCCESS) {
        if (caps.UsagePage != 0x0C || caps.Usage != 1) status = VIPER_ABSENT;
        else if (HidP_GetValueCaps(HidP_Feature, &value, &count, data) == HIDP_STATUS_SUCCESS &&
                 count == 1 && supportsReport(&caps, &value)) status = VIPER_OK;
        else status = VIPER_INVALID;
    }
    HidD_FreePreparsedData(data);
    return status;
}

static int collection(HDEVINFO set, SP_DEVICE_INTERFACE_DATA *iface, USHORT vendor,
                      USHORT product, BYTE number, HANDLE *file) {
    DWORD size = 0;
    SetupDiGetDeviceInterfaceDetailW(set, iface, NULL, 0, &size, NULL);
    if (size < sizeof(SP_DEVICE_INTERFACE_DETAIL_DATA_W)) return VIPER_ABSENT;
    PSP_DEVICE_INTERFACE_DETAIL_DATA_W detail = malloc(size);
    if (!detail) return VIPER_FAILED;
    detail->cbSize = sizeof(*detail);
    SP_DEVINFO_DATA dev = {.cbSize = sizeof(dev)};
    DEVINST parent;
    WCHAR id[MAX_DEVICE_ID_LEN];
    int status = VIPER_ABSENT;
    if (SetupDiGetDeviceInterfaceDetailW(set, iface, detail, size, NULL, &dev) &&
        CM_Get_Parent(&parent, dev.DevInst, 0) == CR_SUCCESS &&
        CM_Get_Device_IDW(parent, id, MAX_DEVICE_ID_LEN, 0) == CR_SUCCESS &&
        matchesParent(id, vendor, product, number)) {
        HANDLE h = CreateFileW(detail->DevicePath, 0, FILE_SHARE_READ | FILE_SHARE_WRITE,
                               NULL, OPEN_EXISTING, 0, NULL);
        if (h == INVALID_HANDLE_VALUE) status = failure(GetLastError());
        else {
            status = inspect(h, vendor, product);
            DEVINST now;
            if (status == VIPER_OK && (CM_Get_Parent(&now, dev.DevInst, 0) != CR_SUCCESS ||
                                      now != parent)) status = VIPER_FAILED;
            if (status == VIPER_OK) *file = h;
            else CloseHandle(h);
        }
    }
    free(detail);
    return status;
}

int viper_find(uint16_t vendor, uint16_t product, uint8_t number, ViperHID **out) {
    *out = NULL;
    GUID hid;
    HidD_GetHidGuid(&hid);
    HDEVINFO set = SetupDiGetClassDevsW(&hid, NULL, NULL, DIGCF_PRESENT | DIGCF_DEVICEINTERFACE);
    if (set == INVALID_HANDLE_VALUE) return failure(GetLastError());
    SP_DEVICE_INTERFACE_DATA iface = {.cbSize = sizeof(iface)};
    HANDLE match = NULL;
    int status = VIPER_ABSENT;
    for (DWORD i = 0;; ++i) {
        if (viper_cancelled()) { status = VIPER_FAILED; break; }
        if (!SetupDiEnumDeviceInterfaces(set, NULL, &hid, i, &iface)) {
            if (GetLastError() != ERROR_NO_MORE_ITEMS) status = failure(GetLastError());
            break;
        }
        HANDLE file = NULL;
        int result = collection(set, &iface, vendor, product, number, &file);
        if (result == VIPER_ABSENT) continue;
        if (result != VIPER_OK) { status = result; break; }
        if (match) { // Never guess between indistinguishable collections.
            CloseHandle(file);
            status = VIPER_INVALID;
            break;
        }
        match = file;
        status = VIPER_OK;
    }
    SetupDiDestroyDeviceInfoList(set);
    if (status == VIPER_OK) {
        *out = malloc(sizeof(ViperHID));
        if (*out) { (*out)->file = match; return VIPER_OK; }
        status = VIPER_FAILED;
    }
    if (match) CloseHandle(match);
    return status;
}

void viper_close(ViperHID *device) {
    CloseHandle(device->file);
    free(device);
}

// HidD returns a Boolean, never a byte count. Only the exact previously
// verified descriptor and buffer contract can yield a successful 91.
int viper_set(ViperHID *device, const uint8_t *report, uint16_t length) {
    if (length != reportSize || report[0]) return -VIPER_INVALID;
    if (viper_cancelled()) return -VIPER_FAILED;
    if (!HidD_SetFeature(device->file, (void *)report, length)) return -failure(GetLastError());
    return reportSize;
}

int viper_get(ViperHID *device, uint8_t *report, uint16_t length) {
    if (length != reportSize || report[0]) return -VIPER_INVALID;
    if (viper_cancelled()) return -VIPER_FAILED;
    if (!HidD_GetFeature(device->file, report, length)) return -failure(GetLastError());
    return report[0] == 0 ? reportSize : -VIPER_INVALID;
}
#endif
