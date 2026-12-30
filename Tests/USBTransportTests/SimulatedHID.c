// Test-only replacement for HIDRaw.c in a temporary copy of the Swift package.
// The real adapter's ioctl calls are covered by HIDRawTests.c.
#include "USBTransport.h"
#undef NDEBUG
#include <assert.h>
#include <errno.h>
#include <stdlib.h>
#include <string.h>

static int active, attempts;
static uint8_t command;

static int scenario(const char *name) {
    const char *selected = getenv("VIPER_FIXTURE");
    return selected && !strcmp(selected, name);
}

int viper_hid_open(const char *path, uint32_t major_number, uint32_t minor_number,
                   uint16_t vendor, uint16_t product) {
    assert(!active && !scenario("no-usb"));
    assert(vendor == 0x1532 && major_number == 241);
    if (product == 0x00e5) {
        assert(minor_number == 5 && !strcmp(path, "/dev/hidraw5"));
        if (scenario("deny-cable")) return -EACCES;
    } else {
        assert(product == 0x00e6 && minor_number == 6 && !strcmp(path, "/dev/hidraw6"));
    }
    active = (int)minor_number;
    return active;
}

void viper_hid_close(int fd) {
    assert(fd == active);
    active = 0;
    command = 0;
}

int viper_hid_set(int fd, const uint8_t *report, uint16_t length) {
    assert(fd == active && !command && length == 91);
    command = report[8];
    assert(command == 0x80 || command == 0x84);
    const uint8_t expected[91] = {
        [2] = 31, [6] = 2, [7] = 7, [8] = command, [89] = command == 0x80 ? 0x85 : 0x81
    };
    assert(!memcmp(report, expected, sizeof(expected)));
    return length;
}

int viper_hid_get(int fd, uint8_t *report, uint16_t length) {
    assert(fd == active && command && length == 91 && report[0] == 0);
    if (scenario("unplug")) return -ENODEV;
    if (scenario("short") || (scenario("partial") && command == 0x84)) return 90;

    // Same 100/255 level and charging flags as ViperFixture in ReportTests.swift.
    const uint8_t reply[91] = {
        [1] = 2, [2] = 31, [6] = 2, [7] = 7, [8] = command,
        [10] = command == 0x80 ? 100 : (fd == 5),
        [89] = command == 0x80 ? 0xe1 : (fd == 5 ? 0x80 : 0x81)
    };
    memcpy(report, reply, sizeof(reply));
    if (scenario("asleep")) report[1] = 4;
    if (scenario("retry") && attempts++ == 0) report[1] = 1;
    if (scenario("corrupt")) report[89] ^= 1;
    command = 0;
    return length;
}
