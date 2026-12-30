#ifdef __APPLE__
// The IOKit plug-in interface uses C macros and COM-style function tables.
// No exclusive open, interface claim, configuration change or HID input tap.
#include "USBTransport.h"
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/usb/IOUSBLib.h>
#include <stdlib.h>
#include <unistd.h>

struct ViperUSB {
    IOUSBDeviceInterface **device;
};

ViperUSB *viper_connect(uint32_t service) {
    IOCFPlugInInterface **plugin = NULL;
    SInt32 score = 0;
    if (IOCreatePlugInInterfaceForService(service, kIOUSBDeviceUserClientTypeID,
            kIOCFPlugInInterfaceID, &plugin, &score) != kIOReturnSuccess || !plugin)
        return NULL;

    IOUSBDeviceInterface **device = NULL;
    HRESULT result = (*plugin)->QueryInterface(plugin,
        CFUUIDGetUUIDBytes(kIOUSBDeviceInterfaceID), (LPVOID *)&device);
    IODestroyPlugInInterface(plugin);
    if (result != S_OK || !device) return NULL;

    ViperUSB *usb = malloc(sizeof(*usb));
    if (usb) usb->device = device;
    else (*device)->Release(device);
    return usb;
}

void viper_disconnect(ViperUSB *usb) {
    (*usb->device)->Release(usb->device);
    free(usb);
}

// HID Set_Report carries the battery query. Get_Report returns the answer.
static int transfer(IOUSBDeviceInterface **device, uint8_t type, uint8_t request,
                    uint8_t interface_number, uint8_t report_id, void *data, uint16_t length) {
    IOUSBDevRequestTO message = {
        .bmRequestType = type, .bRequest = request, .wValue = 0x300 | report_id,
        .wIndex = interface_number, .wLength = length, .pData = data,
        .noDataTimeout = 400, .completionTimeout = 500
    };
    IOReturn status = (*device)->DeviceRequestTO(device, &message);
    if (status != kIOReturnSuccess) return status;
    return message.wLenDone == length ? 0 : kIOReturnUnderrun;
}

int viper_exchange(ViperUSB *usb, uint8_t interface_number, uint8_t report_id,
                   const uint8_t *request, uint16_t request_length,
                   uint8_t *reply, uint16_t reply_length, uint16_t delay_ms) {
    if (request_length) {
        int status = transfer(usb->device, 0x21, 9, interface_number, report_id,
                              (void *)request, request_length);
        if (status) return status;
    }
    if (delay_ms) usleep((useconds_t)delay_ms * 1000);
    return transfer(usb->device, 0xa1, 1, interface_number, report_id, reply, reply_length);
}
#endif
