#pragma once
#include "../../TrayAPI/TrayAPI.h"

#ifdef __cplusplus
extern "C" {
#endif

// Configure the shell on the main thread before entering the Qt event loop.
void tray_endpoint(uint16_t vendor, uint16_t product, uint8_t interface_number);
void tray_links(const char *project, const char *sponsors, const char *coffee,
                const char *issues, const char *privacy);
void tray_launch_mode(const char *mode);

#ifdef __cplusplus
}
#endif
