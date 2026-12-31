// Link only the Linux transport against a simulated hidraw ioctl endpoint.
// /dev/null provides a real character descriptor without touching USB equipment.
#include "USBTransport.h"
#include <assert.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/hidraw.h>
#include <linux/input.h>
#include <stdarg.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>

static struct hidraw_devinfo info = { BUS_USB, 0x1532, 0x00e6 };
static int sets, gets;

int __wrap_ioctl(int fd, unsigned long op, ...) {
    assert(fd >= 0);
    va_list args;
    va_start(args, op);
    int result = 0;
    if (op == HIDIOCGRAWINFO) {
        memcpy(va_arg(args, void *), &info, sizeof(info));
    } else if (op == HIDIOCSFEATURE(91)) {
        const uint8_t *bytes = va_arg(args, const uint8_t *);
        assert(bytes[0] == 0 && bytes[2] == 31 && bytes[8] == 128);
        ++sets;
        result = 91;
    } else if (op == HIDIOCGFEATURE(91)) {
        uint8_t *bytes = va_arg(args, uint8_t *);
        assert(bytes[0] == 0);
        ++gets;
        bytes[1] = 2;
        result = 91;
    } else {
        assert(0 && "unexpected ioctl");
    }
    va_end(args);
    return result;
}

int main(void) {
    struct stat dev;
    assert(stat("/dev/null", &dev) == 0);
    const uint32_t maj = major(dev.st_rdev), min = minor(dev.st_rdev);
    assert(viper_hid_open("/dev/null", maj, min + 1, 0x1532, 0x00e6) == -ENODEV);
    assert(viper_hid_open("/dev/null", maj, min, 0x1532, 0x00e5) == -ENODEV);
    assert(viper_hid_open("/dev/null", maj, min, 0x1234, 0x00e6) == -ENODEV);
    info.bustype = BUS_BLUETOOTH;
    assert(viper_hid_open("/dev/null", maj, min, 0x1532, 0x00e6) == -ENODEV);
    info.bustype = BUS_USB;
    int fd = viper_hid_open("/dev/null", maj, min, 0x1532, 0x00e6);
    assert(fd >= 0 && (fcntl(fd, F_GETFD) & FD_CLOEXEC));
    assert(viper_hid_open("/dev/null", maj, min, 0x1532, 0x00e6) == -EBUSY);
    uint8_t query[91] = { [2] = 31, [8] = 128 }, reply[91] = {0};
    assert(viper_hid_set(fd, query, 1) == -EINVAL);
    assert(viper_hid_get(fd, reply, 1026) == -EINVAL);
    assert(viper_hid_set(fd, query, sizeof(query)) == 91);
    assert(viper_hid_get(fd, reply, sizeof(reply)) == 91);
    assert(sets == 1 && gets == 1 && reply[1] == 2);
    viper_hid_close(fd);
    assert(fcntl(fd, F_GETFD) == -1 && errno == EBADF);
    fd = viper_hid_open("/dev/null", maj, min, 0x1532, 0x00e6);
    assert(fd >= 0);
    viper_hid_close(fd);
    return 0;
}
