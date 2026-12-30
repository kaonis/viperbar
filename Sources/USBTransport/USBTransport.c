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
static int transfer(IOUSBDeviceInterface **device, uint8_t type, uint8_t request, void *data) {
    IOUSBDevRequestTO message = {
        .bmRequestType = type, .bRequest = request, .wValue = 0x300,
        .wIndex = 3, .wLength = 90, .pData = data,
        .noDataTimeout = 400, .completionTimeout = 500
    };
    IOReturn status = (*device)->DeviceRequestTO(device, &message);
    if (status != kIOReturnSuccess) return status;
    return message.wLenDone == 90 ? 0 : kIOReturnUnderrun;
}

int viper_exchange(ViperUSB *usb, const uint8_t request[90], uint8_t reply[90]) {
    int status = transfer(usb->device, 0x21, 9, (void *)request);
    if (status) return status;
    usleep(60000); // Allow the wireless receiver to fetch a response.
    return transfer(usb->device, 0xa1, 1, reply);
}
