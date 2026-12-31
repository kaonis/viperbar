#pragma once
#include "API/LinuxShell.h"
#include <QObject>
#include <QSet>
#include <QVariantMap>
#include <vector>

struct udev;
struct udev_device;
struct udev_monitor;
class QSocketNotifier;

namespace viper {
struct Endpoint {
    uint16_t vendor, product;
    uint8_t interfaceNumber;
    bool operator==(const Endpoint &other) const {
        return vendor == other.vendor && product == other.product && interfaceNumber == other.interfaceNumber;
    }
};

// The parent USB device may have disappeared by the time a removal is delivered.
class DeviceSet {
public:
    explicit DeviceSet(std::vector<Endpoint> endpoints);
    bool update(const QByteArray &path, const Endpoint *present);
private:
    std::vector<Endpoint> endpoints;
    QSet<QByteArray> tracked;
};

class Events final : public QObject {
    Q_OBJECT
public:
    explicit Events(std::vector<Endpoint> endpoints);
    ~Events() override;
    bool watch();
    bool powerSaver() const { return saver; }

signals:
    void deviceChanged();
    void paused(int source, bool active);
    void powerChanged();

private slots:
    void sleep(bool active);
    void screen(bool active);
    void session(const QString &interface, const QVariantMap &changes, const QStringList &invalidated);
    void profile(const QString &interface, const QVariantMap &changes, const QStringList &invalidated);

private:
    void watchDesktop();
    bool watchDevices();
    bool apply(udev_device *device);
    void drain();
    void setPowerSaver(bool enabled);

    DeviceSet devices;
    udev *context = nullptr;
    udev_monitor *monitor = nullptr;
    QSocketNotifier *notifier = nullptr;
    bool saver = false;
};
}  // namespace viper
