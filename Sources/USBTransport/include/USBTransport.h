#pragma once
#include <stdint.h>

typedef struct ViperUSB ViperUSB;
ViperUSB *viper_connect(uint32_t service);
void viper_disconnect(ViperUSB *usb);
int viper_exchange(ViperUSB *usb, const uint8_t request[90], uint8_t reply[90]);
