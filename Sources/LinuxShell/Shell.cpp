#include "Desktop.h"
#include <QApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QFileInfo>
#include <QLockFile>
#include <QStandardPaths>
#include <QTime>
#include <cstdio>

namespace {
viper::Launch launch;
viper::Desktop *desktop = nullptr;
const QString appID = "com.kaonis.ViperBar";
}

void tray_endpoint(uint16_t vendor, uint16_t product, uint8_t interfaceNumber) {
    launch.endpoints.push_back({vendor, product, interfaceNumber});
}

void tray_links(const char *project, const char *sponsors, const char *coffee,
                const char *issues, const char *privacy) {
    launch.links = {QUrl(project), QUrl(sponsors), QUrl(coffee), QUrl(issues), QUrl(privacy)};
}

void tray_launch_mode(const char *mode) { launch.mode = QString::fromUtf8(mode); }

int tray_run(const char *version, TrayCallback callback, void *owner) {
    if (qEnvironmentVariableIsEmpty("DISPLAY") && qEnvironmentVariableIsEmpty("WAYLAND_DISPLAY")
        && qEnvironmentVariableIsEmpty("QT_QPA_PLATFORM")) {
        std::fputs("ViperBar needs a desktop session. Run viper-battery for a single reading.\n", stderr);
        return 1;
    }
    int argc = 1;
    char name[] = "ViperBar";
    char *argv[] = {name, nullptr};
    QApplication app(argc, argv);
    app.setQuitOnLastWindowClosed(false);
    app.setApplicationName("ViperBar");
    app.setOrganizationName("kaonis");
    app.setDesktopFileName(appID);
    launch.version = QString::fromUtf8(version);
    app.setApplicationVersion(launch.version);
    const auto image = app.applicationDirPath() + "/ViperBar.png";
    app.setWindowIcon(QFileInfo::exists(image) ? QIcon(image) : viper::glyph({}, {}));

    auto bus = QDBusConnection::sessionBus();
    QLockFile lock(QDir(QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation))
                       .filePath(appID + ".lock"));
    if (bus.isConnected()) {
        if (!bus.registerService(appID)) {
            auto request = QDBusMessage::createMethodCall(appID, "/ViperBar", appID, "Activate");
            request.setAutoStartService(false);
            request << launch.mode;
            return bus.call(request, QDBus::Block, 1000).type() == QDBusMessage::ReplyMessage ? 0 : 1;
        }
    } else {
        lock.setStaleLockTime(0);
        if (!lock.tryLock(0)) return 1;
    }

    viper::Desktop instance(launch, callback, owner);
    desktop = &instance;
    if (bus.isConnected())
        bus.registerObject("/ViperBar", &instance, QDBusConnection::ExportScriptableSlots
                                                  | QDBusConnection::ExportScriptableInvokables);
    instance.start();
    const int result = app.exec();
    desktop = nullptr;
    return result;
}

void tray_timer(int milliseconds) { desktop->schedule(milliseconds); }
int tray_read(void (*worker)(void *), void *context) { return desktop->read(worker, context); }
void tray_show(int percent, int wired, int charging, const char *status, int checked) {
    desktop->publish({percent, wired != 0, charging, QString::fromUtf8(status),
                      checked ? QTime::currentTime().toString("HH:mm:ss") : QString()});
}
void tray_alert(int latched, int notify) { desktop->alert(latched, notify); }
