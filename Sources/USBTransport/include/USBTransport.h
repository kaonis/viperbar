#pragma once
#include <stdint.h>

typedef struct ViperUSB ViperUSB;
ViperUSB *viper_connect(uint32_t service);
void viper_disconnect(ViperUSB *usb);
int viper_exchange(ViperUSB *usb, uint8_t interface_number, uint8_t report_id,
                   const uint8_t *request, uint16_t request_length,
                   uint8_t *reply, uint16_t reply_length, uint16_t delay_ms);
