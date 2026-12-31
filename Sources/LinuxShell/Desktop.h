#pragma once
#include "Events.h"
#include "Views.h"
#include <QElapsedTimer>
#include <QMenu>
#include <QSettings>
#include <QSystemTrayIcon>
#include <QThread>
#include <QTimer>
#include <memory>

namespace viper {
struct Launch {
    QString version;
    QString mode;
    Links links;
    std::vector<Endpoint> endpoints;
};

class Desktop final : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "com.kaonis.ViperBar")
public:
    Desktop(const Launch &, TrayCallback callback, void *owner);
    ~Desktop() override;
    void start();
    bool read(void (*worker)(void *), void *context);
    void schedule(int milliseconds);
    void publish(Reading sample);
    void alert(bool latched, bool notify);
    Q_SCRIPTABLE void Activate(const QString &mode);

private:
    friend class DesktopTests;
    int dispatch(int kind, int value = 0);
    void render();
    void showSettings();
    void showAbout();
    void showPanel(bool floating);
    void clicked();
    void configureMenu();
    void settingsChanged();

    Launch launch;
    TrayCallback callback;
    void *owner;
    QSettings storage;
    Preferences options;
    DesktopEntry login, launcher;
    Reading reading;
    QElapsedTimer clock;
    QTimer timer;
    Events events;
    std::unique_ptr<QThread> worker;
    bool watching = false;

    QMenu menu;
    QSystemTrayIcon icon;
    QAction *summary, *stamp, *refresh;
    std::unique_ptr<BatteryPanel> panel;
    std::unique_ptr<Settings> settings;
    std::unique_ptr<About> about;
};
}  // namespace viper
