#pragma once
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

enum { TrayStart, TrayRefresh, TrayTimer, TrayDevice, TraySleep, TrayDisplay,
       TrayLock, TraySession, TraySettings, TrayComplete, TrayClick, TrayDismiss };
typedef struct {
    int pace, lowPower, alerts, threshold, latched;
    uint64_t now;
} TrayOptions;

typedef int (*TrayCallback)(void *, int, int, TrayOptions);
int tray_run(const char *version, TrayCallback callback, void *owner);
int tray_read(void (*worker)(void *), void *context);
void tray_timer(int milliseconds);
void tray_show(int percent, int wired, int charging, const char *status, int checked);
void tray_alert(int latched, int notify);

#ifdef __cplusplus
}
#endif
