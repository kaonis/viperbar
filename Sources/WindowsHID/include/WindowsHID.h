#pragma once
#ifdef _WIN32
#include <stdint.h>

typedef struct ViperHID ViperHID;
enum { VIPER_OK, VIPER_ABSENT, VIPER_DENIED, VIPER_BUSY, VIPER_INVALID, VIPER_FAILED };

// Always consumes context through operation exactly once. On timeout the
// operation can finish later and must own everything it still needs.
int viper_sample(void (*operation)(void *, int), void *context);
int viper_find(uint16_t vendor, uint16_t product, uint8_t interfaceNumber, ViperHID **out);
void viper_close(ViperHID *device);
int viper_set(ViperHID *device, const uint8_t *report, uint16_t length);
int viper_get(ViperHID *device, uint8_t *report, uint16_t length);
void viper_delay(uint16_t milliseconds);
#endif
