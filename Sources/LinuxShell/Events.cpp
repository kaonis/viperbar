#include "Events.h"
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusReply>
#include <QSocketNotifier>
#include <algorithm>
#include <libudev.h>
#include <utility>

namespace viper {
DeviceSet::DeviceSet(std::vector<Endpoint> list) : endpoints(std::move(list)) {}

bool DeviceSet::update(const QByteArray &path, const Endpoint *present) {
    if (path.isEmpty()) return false;
    const bool match = present && std::find(endpoints.begin(), endpoints.end(), *present) != endpoints.end();
    if (!match) return tracked.remove(path) > 0;
    if (tracked.contains(path)) return false;
    tracked.insert(path);
    return true;
}

Events::Events(std::vector<Endpoint> endpoints) : devices(std::move(endpoints)) {}

Events::~Events() {
    delete notifier;
    if (monitor) udev_monitor_unref(monitor);
    if (context) udev_unref(context);
}

bool Events::watch() {
    watchDesktop();
    return watchDevices();
}

bool Events::watchDevices() {
    context = udev_new();
    if (!context) return false;
    monitor = udev_monitor_new_from_netlink(context, "udev");
    if (!monitor || udev_monitor_filter_add_match_subsystem_devtype(monitor, "hidraw", nullptr) < 0
        || udev_monitor_enable_receiving(monitor) < 0) return false;
    const int fd = udev_monitor_get_fd(monitor);
    if (fd < 0) return false;
    // Subscribe before taking the snapshot, so a switch cannot fall into a gap.
    notifier = new QSocketNotifier(fd, QSocketNotifier::Read, this);
    connect(notifier, &QSocketNotifier::activated, this, &Events::drain);
    auto *scan = udev_enumerate_new(context);
    if (!scan) return false;
    const bool ok = udev_enumerate_add_match_subsystem(scan, "hidraw") == 0
                    && udev_enumerate_scan_devices(scan) == 0;
    if (ok) {
        udev_list_entry *entry;
        udev_list_entry_foreach(entry, udev_enumerate_get_list_entry(scan)) {
            auto *device = udev_device_new_from_syspath(context, udev_list_entry_get_name(entry));
            if (!device) continue;
            apply(device);
            udev_device_unref(device);
        }
    }
    udev_enumerate_unref(scan);
    return ok;
}

bool Events::apply(udev_device *device) {
    const QByteArray path(udev_device_get_syspath(device));
    const QByteArray action(udev_device_get_action(device));
    if (action == "remove") return devices.update(path, nullptr);
    if (!action.isEmpty() && action != "add" && action != "change") return false;
    auto *iface = udev_device_get_parent_with_subsystem_devtype(device, "usb", "usb_interface");
    auto *usb = iface ? udev_device_get_parent_with_subsystem_devtype(iface, "usb", "usb_device") : nullptr;
    if (!usb) return false;
    bool v, p, i;
    const auto vendor = QByteArray(udev_device_get_sysattr_value(usb, "idVendor")).toUShort(&v, 16);
    const auto product = QByteArray(udev_device_get_sysattr_value(usb, "idProduct")).toUShort(&p, 16);
    const auto number = QByteArray(udev_device_get_sysattr_value(iface, "bInterfaceNumber")).toUShort(&i, 16);
    if (!v || !p || !i || number > 255) return false;
    const Endpoint endpoint{vendor, product, static_cast<uint8_t>(number)};
    return devices.update(path, &endpoint);
}

void Events::drain() {
    bool changed = false;
    while (auto *device = udev_monitor_receive_device(monitor)) {
        changed |= apply(device);
        udev_device_unref(device);
    }
    if (changed) emit deviceChanged();
}

namespace {
const QString login = "org.freedesktop.login1";
const QString manager = login + ".Manager";
const QString sessionInterface = login + ".Session";
const QString properties = "org.freedesktop.DBus.Properties";
const QString profiles = "org.freedesktop.UPower.PowerProfiles";
const QString legacyProfiles = "net.hadess.PowerProfiles";

// A bounded snapshot at startup only. Never activate optional system services.
QDBusMessage snapshot(const QDBusConnection &bus, const QString &service,
                      const QString &path, const QString &interface,
                      const QString &method, const QVariantList &args = {}) {
    auto call = QDBusMessage::createMethodCall(service, path, interface, method);
    call.setAutoStartService(false);
    call.setArguments(args);
    return bus.call(call, QDBus::Block, 200);
}
}  // namespace

void Events::watchDesktop() {
    auto system = QDBusConnection::systemBus();
    auto user = QDBusConnection::sessionBus();
    if (system.isConnected()) {
        const QString root = "/org/freedesktop/login1";
        system.connect(login, root, manager, "PrepareForSleep", this, SLOT(sleep(bool)));
        const QDBusReply<QDBusObjectPath> current = snapshot(
            system, login, root, manager, "GetSessionByPID", {uint(QCoreApplication::applicationPid())});
        if (current.isValid()) {
            const auto path = current.value().path();
            system.connect(login, path, properties, "PropertiesChanged", this,
                           SLOT(session(QString,QVariantMap,QStringList)));
            for (const QString &key : {QString("Active"), QString("LockedHint")}) {
                const QDBusReply<QDBusVariant> state =
                    snapshot(system, login, path, properties, "Get", {sessionInterface, key});
                if (state.isValid()) session(sessionInterface, {{key, state.value().variant()}}, {});
            }
        }
        // Both service names are in use. Watch just one when both aliases exist.
        for (const auto &name : {profiles, legacyProfiles}) {
            const auto path = name == profiles ? "/org/freedesktop/UPower/PowerProfiles" : "/net/hadess/PowerProfiles";
            system.connect(name, path, properties, "PropertiesChanged", this,
                           SLOT(profile(QString,QVariantMap,QStringList)));
            const QDBusReply<QDBusVariant> state =
                snapshot(system, name, path, properties, "Get", {name, "ActiveProfile"});
            if (state.isValid()) {
                setPowerSaver(state.value().variant().toString() == "power-saver");
                break;
            }
        }
    }
    if (!user.isConnected()) return;
    const QString screenSaver = "org.freedesktop.ScreenSaver";
    for (const auto *path : {"/ScreenSaver", "/org/freedesktop/ScreenSaver"}) {
        user.connect(screenSaver, path, screenSaver, "ActiveChanged", this, SLOT(screen(bool)));
        const QDBusReply<bool> active = snapshot(user, screenSaver, path, screenSaver, "GetActive");
        if (active.isValid()) {
            screen(active.value());
            break;
        }
    }
}

void Events::sleep(bool active) { emit paused(TraySleep, active); }
void Events::screen(bool active) { emit paused(TrayDisplay, active); }

void Events::session(const QString &interface, const QVariantMap &changes, const QStringList &) {
    if (interface != sessionInterface) return;
    if (changes.contains("Active")) emit paused(TraySession, !changes.value("Active").toBool());
    if (changes.contains("LockedHint")) emit paused(TrayLock, changes.value("LockedHint").toBool());
}

void Events::profile(const QString &interface, const QVariantMap &changes, const QStringList &) {
    if ((interface == profiles || interface == legacyProfiles) && changes.contains("ActiveProfile"))
        setPowerSaver(changes.value("ActiveProfile").toString() == "power-saver");
}

void Events::setPowerSaver(bool enabled) {
    if (enabled == saver) return;
    saver = enabled;
    emit powerChanged();
}
}  // namespace viper
