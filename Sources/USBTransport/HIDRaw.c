#ifdef __linux__
#include "USBTransport.h"
#include <errno.h>
#include <fcntl.h>
#include <sys/file.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <unistd.h>

// Swift's Static Linux SDK has the ioctl macros but no kernel headers.
// Check the small ABI used by both builds against Linux UAPI on native builds.
struct raw_info {
    uint32_t bus;
    int16_t vendor, product;
};
#define RAW_INFO _IOR('H', 0x03, struct raw_info)
#define SET_FEATURE(n) _IOC(_IOC_WRITE | _IOC_READ, 'H', 0x06, (n))
#define GET_FEATURE(n) _IOC(_IOC_WRITE | _IOC_READ, 'H', 0x07, (n))
#define USB_BUS 0x03

#if __has_include(<linux/hidraw.h>)
#include <linux/hidraw.h>
#include <linux/input.h>
#include <stddef.h>
_Static_assert(USB_BUS == BUS_USB && RAW_INFO == HIDIOCGRAWINFO, "Unexpected hidraw device ABI");
_Static_assert(offsetof(struct raw_info, vendor) == offsetof(struct hidraw_devinfo, vendor)
            && offsetof(struct raw_info, product) == offsetof(struct hidraw_devinfo, product),
               "Unexpected hidraw identity layout");
_Static_assert(SET_FEATURE(91) == HIDIOCSFEATURE(91) && GET_FEATURE(91) == HIDIOCGFEATURE(91),
               "Unexpected hidraw feature ABI");
#endif

int viper_hid_open(const char *path, uint32_t major_number, uint32_t minor_number,
                   uint16_t vendor, uint16_t product) {
    int fd = open(path, O_RDWR | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW);
    if (fd < 0) return -errno;
    struct stat status;
    struct raw_info info;
    if (fstat(fd, &status) != 0 || !S_ISCHR(status.st_mode)
        || major(status.st_rdev) != major_number || minor(status.st_rdev) != minor_number
        || ioctl(fd, RAW_INFO, &info) != 0 || info.bus != USB_BUS
        || (uint16_t)info.vendor != vendor || (uint16_t)info.product != product) {
        close(fd);
        return -ENODEV;
    }
    // Keep the CLI and tray from consuming one another's replies. This advisory
    // lock belongs to the descriptor and never detaches a kernel driver.
    if (flock(fd, LOCK_EX | LOCK_NB) < 0) {
        int error = errno == EWOULDBLOCK ? EBUSY : errno;
        close(fd);
        return -error;
    }
    return fd;
}

void viper_hid_close(int fd) {
    close(fd);
}

// Linux usbhid counts byte zero on both operations, including when report ID == 0.
// No input events, raw writes, interface claims or USB driver changes.
int viper_hid_set(int fd, const uint8_t *report, uint16_t length) {
    if (length < 2 || length > 1025) return -EINVAL;
    int count = ioctl(fd, SET_FEATURE(length), report);
    return count < 0 ? -errno : count;
}

int viper_hid_get(int fd, uint8_t *report, uint16_t length) {
    if (length < 2 || length > 1025) return -EINVAL;
    int count = ioctl(fd, GET_FEATURE(length), report);
    return count < 0 ? -errno : count;
}
#endif
