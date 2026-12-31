// Substitute only the OS boundary. Exercise the shipping selector and buffer checks.
#include <windows.h>
#include <cfgmgr32.h>
#include <hidsdi.h>
#include <setupapi.h>
#include <assert.h>
#include <stdio.h>
#include <wchar.h>

static int candidates = 1, opens, closes, released, destroyed, writes;
static DWORD denied;
static WCHAR *fixtureParent = L"USB\\VID_1532&PID_00E6&MI_03\\fixture";
static USHORT product = 0xE6;
static HIDP_CAPS caps;
static HIDP_VALUE_CAPS value;
static HANDLE fakeOpen(DWORD access, DWORD sharing) {
    ++opens;
    assert(access == 0 && sharing == (FILE_SHARE_READ | FILE_SHARE_WRITE));
    if (denied) { SetLastError(denied); return INVALID_HANDLE_VALUE; }
    return (HANDLE)1;
}
static BOOL next(int index) {
    if (index < candidates) return TRUE;
    SetLastError(ERROR_NO_MORE_ITEMS);
    return FALSE;
}
static int fakeDetail(DWORD *size, SP_DEVINFO_DATA *dev) {
    if (size) *size = sizeof(SP_DEVICE_INTERFACE_DETAIL_DATA_W);
    if (dev) dev->DevInst = 1;
    return dev != NULL;
}
static int fakeAttributes(HIDD_ATTRIBUTES *out) {
    out->VendorID = 0x1532;
    out->ProductID = product;
    return TRUE;
}

#define HidD_GetHidGuid(g) ((void)0)
#define SetupDiGetClassDevsW(...) ((HDEVINFO)1)
#define SetupDiEnumDeviceInterfaces(a,b,c,i,e) next(i)
#define SetupDiGetDeviceInterfaceDetailW(a,b,c,d,size,dev) fakeDetail(size,dev)
#define SetupDiDestroyDeviceInfoList(a) (++destroyed)
#define CM_Get_Parent(p,d,f) (*(p)=2, CR_SUCCESS)
#define CM_Get_Device_IDW(p,s,n,f) (wcscpy_s(s,n,fixtureParent), CR_SUCCESS)
#define CreateFileW(p,a,s,...) fakeOpen(a,s)
#define CloseHandle(h) (++closes)
#define HidD_GetAttributes(h,a) fakeAttributes(a)
#define HidD_GetPreparsedData(h,d) (*(d)=NULL, TRUE)
#define HidD_FreePreparsedData(d) (++released)
static void copyCaps(HIDP_CAPS *out) { *out = caps; }
static void copyValue(HIDP_VALUE_CAPS *out) { *out = value; }
#define HidP_GetCaps(d,c) (copyCaps(c), HIDP_STATUS_SUCCESS)
#define HidP_GetValueCaps(t,v,n,d) (copyValue(v), HIDP_STATUS_SUCCESS)
#define HidD_SetFeature(h,p,n) (++writes, TRUE)
#define HidD_GetFeature(h,p,n) (TRUE)
#include "../../Sources/WindowsHID/WindowsHID.c"
#undef CloseHandle

// Model a driver that ignores cancellation. The first caller must return,
// but a second caller cannot acquire the sample lock or issue any query.
typedef struct { HANDLE unblock, done; } Pending;

static void stall(void *context, int status) {
    Pending *pending = context;
    assert(status == VIPER_OK);
    uint8_t bytes[91] = {0};
    assert(WaitForSingleObject(pending->unblock, 12000) == WAIT_OBJECT_0);
    assert(viper_cancelled());
    assert(viper_set(NULL, bytes, 91) == -VIPER_FAILED);
    SetEvent(pending->done);
}

static void record(void *context, int status) {
    *(int *)context = status;
}

static void testTimeout(void) {
    Pending pending = {CreateEventW(NULL, TRUE, FALSE, NULL), CreateEventW(NULL, TRUE, FALSE, NULL)};
    assert(pending.unblock && pending.done);
    assert(viper_sample(stall, &pending) == VIPER_FAILED);
    int observed = -1;
    assert(viper_sample(record, &observed) == VIPER_OK && observed == VIPER_BUSY);
    SetEvent(pending.unblock);
    assert(WaitForSingleObject(pending.done, 3000) == WAIT_OBJECT_0);
    assert(viper_sample(record, &observed) == VIPER_OK && observed == VIPER_OK);
    CloseHandle(pending.unblock);
    CloseHandle(pending.done);
}

static ViperHID *find(int expected) {
    int before = destroyed;
    ViperHID *file = NULL;
    assert(viper_find(0x1532, 0xE6, 3, &file) == expected);
    assert(destroyed == before + 1);
    assert((file != NULL) == (expected == VIPER_OK));
    return file;
}

int main(void) {
    caps.UsagePage = 12;
    caps.Usage = 1;
    caps.FeatureReportByteLength = 91;
    caps.NumberFeatureValueCaps = 1;
    value.UsagePage = 0xff00;
    value.NotRange.Usage = 2;
    value.ReportCount = 90;
    value.BitSize = 8;
    assert(!matchesParent(L"USB\\VID_1532&PID_00E6&MI_030\\test", 0x1532, 0xe6, 3));
    assert(!matchesParent(L"HID\\VID_1532&PID_00E6&MI_03\\test", 0x1532, 0xe6, 3));
    assert(!matchesParent(fixtureParent, 0x1532, 0xe5, 3));
    assert(!matchesParent(fixtureParent, 0x1532, 0xe6, 2));
    assert(!matchesParent(fixtureParent, 0x1531, 0xe6, 3));
    candidates = 0; find(VIPER_ABSENT);
    candidates = 1;
    product = 0xE5; find(VIPER_ABSENT);
    product = 0xE6;
    caps.UsagePage = 1;
    caps.Usage = 2; find(VIPER_ABSENT);
    caps.Usage = 6; find(VIPER_ABSENT);
    caps.UsagePage = 12; caps.Usage = 1;
    caps.FeatureReportByteLength = 90; find(VIPER_INVALID);
    caps.FeatureReportByteLength = 92; find(VIPER_INVALID);
    caps.FeatureReportByteLength = 91;
    caps.InputReportByteLength = 16; find(VIPER_INVALID);
    caps.InputReportByteLength = 0;
    value.ReportID = 2; find(VIPER_INVALID);
    value.ReportID = 0;
    value.ReportCount = 89; find(VIPER_INVALID);
    value.ReportCount = 90;
    candidates = 2; find(VIPER_INVALID);
    candidates = 1;
    assert(opens == closes && released == closes - 1);
    denied = ERROR_ACCESS_DENIED; find(VIPER_DENIED);
    denied = ERROR_SHARING_VIOLATION; find(VIPER_BUSY);
    denied = 0;
    ViperHID *file = find(VIPER_OK);
    uint8_t bytes[92] = {0};
    assert(viper_get(file, bytes, 90) == -VIPER_INVALID);
    assert(viper_set(file, bytes, 92) == -VIPER_INVALID);
    bytes[0] = 1;
    assert(viper_set(file, bytes, 91) == -VIPER_INVALID);
    assert(viper_get(file, bytes, 91) == -VIPER_INVALID);
    assert(writes == 0);
    bytes[0] = 0;
    assert(viper_set(file, bytes, 91) == 91 && writes == 1);
    assert(viper_get(file, bytes, 91) == 91);
    viper_close(file);
    assert(opens == closes + 2);
    testTimeout();
    assert(writes == 1);
    puts("Verified collection selection, framing, access, cleanup and post-timeout serialization.");
}
