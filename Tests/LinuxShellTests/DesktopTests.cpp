#include "Desktop.h"
#include <QCheckBox>
#include <QComboBox>
#include <QGroupBox>
#include <QLabel>
#include <QProcess>
#include <QPushButton>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <atomic>

namespace viper {
namespace {
struct Trace {
    QList<int> events;
    bool visible = false;
    static int receive(void *context, int kind, int, TrayOptions) {
        auto &trace = *static_cast<Trace *>(context);
        trace.events.append(kind);
        if (kind == TrayDismiss) trace.visible = false;
        if (kind != TrayClick) return 0;
        if (trace.visible) return -1;
        trace.visible = true;
        return 1;
    }
};

const Reading wireless{39, false, 0, "Viper V4 Pro", "20:17:12"};
const Reading cable{46, true, 1, "Viper V4 Pro", "20:17:12"};
const Reading offline{-1, false, -1, "Connect the mouse or its receiver.", "20:18:30"};
const Links links{QUrl("https://example.org/project"), QUrl("https://example.org/sponsors"),
                  QUrl("https://example.org/coffee"), QUrl("https://example.org/issues"),
                  QUrl("https://example.org/privacy")};

void snapshot(QWidget &widget, const QString &name) {
    const auto path = qEnvironmentVariable("VIPERBAR_SHOTS");
    if (path.isEmpty()) return;
    widget.show();
    QCoreApplication::processEvents();
    QVERIFY(widget.grab().save(QDir(path).filePath(name + ".png")));
    widget.hide();
}
}  // namespace

class DesktopTests final : public QObject {
    Q_OBJECT
    QTemporaryDir config;

private slots:
    void initTestCase() {
        QVERIFY(config.isValid());
        QCoreApplication::setOrganizationName("ViperBarTests");
        QSettings::setPath(QSettings::NativeFormat, QSettings::UserScope, config.path());
        QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, config.path());
        QApplication::setQuitOnLastWindowClosed(false);
        const auto image = qEnvironmentVariable("VIPERBAR_TEST_ICON");
        QApplication::setWindowIcon(image.isEmpty() ? glyph(cable, {}) : QIcon(image));
    }

    void filterUSBEvents() {
        const Endpoint wired{0x1532, 0xe5, 3}, receiver{0x1532, 0xe6, 3};
        const Endpoint pointer{0x1532, 0xe6, 1}, unrelated{0x0102, 0xe6, 3};
        DeviceSet devices({wired, receiver});
        QVERIFY(!devices.update("0", &unrelated));
        QVERIFY(!devices.update("1", &pointer));
        QVERIFY(!devices.update("1", nullptr));
        QVERIFY(devices.update("2", &receiver));
        QVERIFY(!devices.update("2", &receiver));
        QVERIFY(devices.update("3", &wired));
        QVERIFY(devices.update("2", nullptr));
        QVERIFY(!devices.update("2", nullptr));
        QVERIFY(devices.update("3", &unrelated));
        QVERIFY(!devices.update("3", nullptr));
    }

    void lockAndPowerEvents() {
        Events events({});
        QSignalSpy pauses(&events, &Events::paused);
        QSignalSpy power(&events, &Events::powerChanged);
        QVERIFY(QMetaObject::invokeMethod(&events, "sleep", Q_ARG(bool, true)));
        QVERIFY(QMetaObject::invokeMethod(&events, "screen", Q_ARG(bool, true)));
        const auto session = QString("org.freedesktop.login1.Session");
        const QVariantMap lock{{"LockedHint", true}, {"Active", false}};
        QVERIFY(QMetaObject::invokeMethod(&events, "session", Q_ARG(QString, session),
                                         Q_ARG(QVariantMap, lock), Q_ARG(QStringList, {})));
        QCOMPARE(pauses.size(), 4);
        QCOMPARE(pauses[0][0].toInt(), int(TraySleep));
        QCOMPARE(pauses[1][0].toInt(), int(TrayDisplay));
        QCOMPARE(pauses[2][0].toInt(), int(TraySession));
        QCOMPARE(pauses[3][0].toInt(), int(TrayLock));
        for (const auto &signal : pauses) QVERIFY(signal[1].toBool());
        const QVariantMap saver{{"ActiveProfile", "power-saver"}};
        for (const auto *name : {"org.freedesktop.UPower.PowerProfiles", "net.hadess.PowerProfiles"})
            QVERIFY(QMetaObject::invokeMethod(&events, "profile", Q_ARG(QString, QString(name)),
                                             Q_ARG(QVariantMap, saver), Q_ARG(QStringList, {})));
        QCOMPARE(power.size(), 1);
        QVERIFY(events.powerSaver());
        const QVariantMap normal{{"ActiveProfile", "balanced"}};
        QVERIFY(QMetaObject::invokeMethod(&events, "profile", Q_ARG(QString, "net.hadess.PowerProfiles"),
                                         Q_ARG(QVariantMap, normal), Q_ARG(QStringList, {})));
        QCOMPARE(power.size(), 2);
        QVERIFY(!events.powerSaver());
    }

    void preferencesStayInRange() {
        QSettings storage(config.filePath("preferences.ini"), QSettings::IniFormat);
        storage.setValue("interval", 1);
        storage.setValue("threshold", 200);
        storage.setValue("latched", true);
        auto p = Preferences::load(storage);
        QCOMPARE(p.pace, 10);
        QCOMPARE(p.threshold, 20);
        QVERIFY(!p.alerts && !p.latched && !p.saver && !p.number);
        p.number = p.white = p.grips = p.alerts = p.latched = true;
        p.threshold = 15;
        p.pace = 30;
        p.save(storage);
        const auto saved = Preferences::load(storage);
        QVERIFY(saved.number && saved.white && saved.grips && saved.alerts && saved.latched);
        QCOMPARE(saved.threshold, 15);
        QCOMPARE(saved.pace, 30);
    }

    void startupOnlyOwnsItsFile() {
        QTemporaryDir home;
        QVERIFY(home.isValid());
        DesktopEntry login(home.path(), home.filePath("My 100% $pecial/ViperBar"));
        QString error;
        QVERIFY(!login.enabled());
        QVERIFY(login.setEnabled(true, error));
        QVERIFY(login.enabled());
        const auto file = home.filePath("autostart/com.kaonis.ViperBar.desktop");
        QCOMPARE(QProcess::execute("desktop-file-validate", {file}), 0);
        DesktopEntry launcher(home.path(), home.filePath("My Viper/ViperBar"), DesktopEntry::Launcher);
        QVERIFY(!launcher.enabled());
        QVERIFY(launcher.setEnabled(true, error));
        QVERIFY(launcher.enabled());
        QCOMPARE(QProcess::execute("desktop-file-validate",
                                   {home.filePath("applications/com.kaonis.ViperBar.desktop")}), 0);
        QVERIFY(launcher.setEnabled(false, error));
        QVERIFY(login.enabled());
        QVERIFY(DesktopEntry::execLine("ViperBar").isEmpty());
        QVERIFY(DesktopEntry::execLine("/bad\nExec=wrong").isEmpty());
        QVERIFY(login.setEnabled(false, error));
        QVERIFY(!QFileInfo::exists(file));
        QFile other(file);
        QVERIFY(other.open(QIODevice::WriteOnly));
        other.write("owned by the user");
        other.close();
        QVERIFY(!login.setEnabled(true, error));
        QVERIFY(!login.setEnabled(false, error));
        QVERIFY(other.open(QIODevice::ReadOnly));
        QCOMPARE(other.readAll(), "owned by the user");
    }

    void labelsAndIcons() {
        QCOMPARE(cable.status(), "Charging");
        QCOMPARE(wireless.status(), "On battery");
        QCOMPARE(offline.status(), offline.modelOrError);
        QVERIFY(wireless.summary().contains("39%"));
        auto sample = wireless;
        sample.charging = -1;
        QCOMPARE(sample.status(), "Charge state unknown");
        sample.percent = 100;
        QCOMPARE(sample.status(), "Full");
        Preferences p;
        auto icon = [&p](const Reading &r) { return glyph(r, p).pixmap(32).toImage(); };
        const auto black = icon(wireless);
        p.white = true;
        const auto white = icon(wireless);
        QVERIFY(black != white);
        p.grips = true;
        QVERIFY(white != icon(wireless));
        const auto fallback = icon(offline);
        p.number = true;
        QCOMPARE(fallback, icon(offline));
        QVERIFY(icon(sample) != icon(wireless));
        sample.percent = 0;
        QVERIFY(icon(sample) != fallback);
    }

    void cachedPanelAndKeyboard() {
        Trace trace;
        Desktop app({}, Trace::receive, &trace);
        app.publish(wireless);
        QVERIFY(!app.timer.isActive());
        app.clicked();
        QVERIFY(app.panel->isVisible());
        QCOMPARE(app.panel->findChild<QLabel *>("amount")->text(), "39%");
        app.clicked();
        QVERIFY(!app.panel->isVisible());
        app.clicked();
        QTest::keyClick(app.panel.get(), Qt::Key_Escape);
        QVERIFY(!app.panel->isVisible());
        QCOMPARE(trace.events.count(TrayDismiss), 2);
        QVERIFY(!trace.events.contains(TrayRefresh));
        app.clicked();
        QTest::mouseClick(app.panel->findChild<QPushButton *>("refresh"), Qt::LeftButton);
        QCOMPARE(trace.events.count(TrayRefresh), 1);
        app.publish(offline);
        QVERIFY(app.panel->findChild<QLabel *>("amount")->isHidden());
        QVERIFY(!app.icon.toolTip().contains("39%"));
        app.showSettings();
        QVERIFY(!app.panel->isVisible());
        QTest::mouseClick(app.settings->findChild<QCheckBox *>("number"), Qt::LeftButton);
        QVERIFY(app.options.number);
        QVERIFY(!trace.events.contains(TraySettings));
        QVERIFY(!app.timer.isActive());
        QTest::keyClick(app.settings.get(), Qt::Key_Escape);
        QVERIFY(!app.settings->isVisible());
    }

    void workerAndOneShotTimer() {
        Trace trace;
        Desktop app({}, Trace::receive, &trace);
        app.schedule(20);
        QVERIFY(app.timer.isSingleShot());
        QTRY_COMPARE_WITH_TIMEOUT(trace.events.count(TrayTimer), 1, 1500);
        QVERIFY(!app.timer.isActive());
        app.schedule(600000);
        app.schedule(0);
        QVERIFY(!app.timer.isActive());
        std::atomic_int calls{0};
        auto work = [](void *p) { ++*static_cast<std::atomic_int *>(p); };
        QVERIFY(app.read(work, &calls));
        QVERIFY(!app.read(work, &calls));
        QTRY_COMPARE_WITH_TIMEOUT(trace.events.count(TrayComplete), 1, 1500);
        QCOMPARE(calls.load(), 1);
        QVERIFY(!app.worker);
    }

    void aboutRequiresAClick() {
        About view("1.1.0-preview.1", links);
        QSignalSpy launches(&view, &About::openLink);
        view.show();
        QCOMPARE(launches.size(), 0);
        for (const auto *action : {"sponsors", "coffee", "privacy", "github", "issues"})
            QTest::mouseClick(view.findChild<QPushButton *>(action), Qt::LeftButton);
        QCOMPARE(launches.size(), 5);
        QCOMPARE(launches[0][0].toUrl(), links.sponsors);
        QCOMPARE(launches[1][0].toUrl(), links.coffee);
        QCOMPARE(launches[2][0].toUrl(), links.privacy);
        QCOMPARE(launches[3][0].toUrl(), links.project);
        QCOMPARE(launches[4][0].toUrl(), links.issues);
        snapshot(view, "about-linux");
    }

    void panelStates() {
        Preferences options;
        DesktopEntry login(config.path(), "/opt/ViperBar");
        BatteryPanel view(false);
        view.render(cable, options, false, true);
        snapshot(view, "tray-linux");
        view.render(offline, options, false, true);
        snapshot(view, "offline-linux");
        DesktopEntry launcher(config.path(), "/opt/ViperBar", DesktopEntry::Launcher);
        Settings settings(options, login, launcher);
        settings.render(cable, options, false);
        snapshot(settings, "settings-linux");
        settings.show();
        const auto *preview = settings.findChild<QLabel *>("mousePreview");
        QVERIFY(preview && preview->size().height() >= preview->pixmap().deviceIndependentSize().height());
        const auto *grips = settings.findChild<QCheckBox *>("tapes");
        QVERIFY(grips);
        const auto bottom = preview->mapTo(&settings, QPoint(0, preview->height())).y();
        const auto top = grips->mapTo(&settings, QPoint(0, 0)).y();
        QVERIFY2(bottom <= top, qPrintable(QString("mouse bottom %1, grips top %2").arg(bottom).arg(top)));
        const auto groups = settings.findChildren<QGroupBox *>();
        QCOMPARE(groups.size(), 3);
        for (int i = 1; i < groups.size(); ++i)
            QVERIFY(groups[i]->geometry().top() >= groups[i - 1]->geometry().bottom() + 6);
        for (const char *id : {"launcher", "startup"}) {
            auto *toggle = settings.findChild<QCheckBox *>(id);
            QVERIFY(toggle && !toggle->isChecked());
            toggle->click();
            QVERIFY(toggle->isChecked());
        }
        QVERIFY(login.enabled() && launcher.enabled());
        settings.findChild<QCheckBox *>("startup")->click();
        QVERIFY(!login.enabled() && launcher.enabled());
    }
};
}  // namespace viper

QTEST_MAIN(viper::DesktopTests)
#include "DesktopTests.moc"
