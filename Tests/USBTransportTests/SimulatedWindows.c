// Used only in a temporary copy. Keep the real worker, CLI and Swift driver.
#include "WindowsHID.h"
#include <stdlib.h>
#include <string.h>
#include <windows.h>

struct ViperHID { int wired, requests, command; };

static int scenario(const char *name) {
    char value[32];
    DWORD size = GetEnvironmentVariableA("VIPER_FIXTURE", value, sizeof(value));
    return size && size < sizeof(value) && !strcmp(value, name);
}

int viper_find(uint16_t vendor, uint16_t product, uint8_t number, ViperHID **out) {
    if (scenario("no-usb")) exit(90);
    if (vendor != 0x1532 || (product != 0xe5 && product != 0xe6) || number != 3) exit(91);
    int wired = product == 0xe5;
    if (scenario("none") || (wired && !scenario("both") && !scenario("fallback"))) return VIPER_ABSENT;
    if (scenario("denied") || (wired && scenario("fallback"))) return VIPER_DENIED;
    if (scenario("busy")) return VIPER_BUSY;
    *out = calloc(1, sizeof(ViperHID));
    (*out)->wired = wired;
    return VIPER_OK;
}

void viper_close(ViperHID *device) { free(device); }

int viper_set(ViperHID *device, const uint8_t *report, uint16_t length) {
    if (length != 91 || report[0] || report[2] != 31 || report[6] != 2 || report[7] != 7 ||
        (report[8] != 128 && report[8] != 132)) exit(92);
    device->command = report[8];
    device->requests++;
    if (scenario("timeout")) Sleep(10000);
    if (scenario("unplug")) return -VIPER_FAILED;
    return scenario("short") ? 90 : length;
}

int viper_get(ViperHID *device, uint8_t *report, uint16_t length) {
    if (length != 91 || report[0]) exit(93);
    int charge = device->command == 132;
    if (charge && scenario("partial")) return -VIPER_FAILED;
    report[1] = scenario("asleep") ? 4 : scenario("retry") && device->requests == 1 ? 1 : 2;
    report[2] = 31;
    report[6] = 2;
    report[7] = 7;
    report[8] = device->command;
    report[10] = charge ? device->wired : 100;
    report[89] = 0x02 ^ 7 ^ report[8] ^ report[10];
    if (scenario("corrupt")) report[89]++;
    if (scenario("numbered")) report[0] = 1;
    return length;
}
