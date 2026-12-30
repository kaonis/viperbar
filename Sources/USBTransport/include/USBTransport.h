#pragma once
#include <stdint.h>

#ifdef __APPLE__
typedef struct ViperUSB ViperUSB;
ViperUSB *viper_connect(uint32_t service);
void viper_disconnect(ViperUSB *usb);
int viper_exchange(ViperUSB *usb, uint8_t interface_number, uint8_t report_id,
                   const uint8_t *request, uint16_t request_length,
                   uint8_t *reply, uint16_t reply_length, uint16_t delay_ms);
#elif defined(__linux__)
// Returns a verified file descriptor or a negative errno.
int viper_hid_open(const char *path, uint32_t major_number, uint32_t minor_number,
                   uint16_t vendor, uint16_t product);
void viper_hid_close(int fd);
int viper_hid_set(int fd, const uint8_t *report, uint16_t length);
int viper_hid_get(int fd, uint8_t *report, uint16_t length);
#endif
