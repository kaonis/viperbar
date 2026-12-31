#include "Desktop.h"
#include <QApplication>
#include <QDesktopServices>
#include <QMessageBox>
#include <QStandardPaths>
#include <QShortcut>
#include <QTime>

namespace viper {
namespace {
void shortcuts(QDialog *window) {
    QObject::connect(new QShortcut(QKeySequence::Close, window), &QShortcut::activated, window, &QDialog::reject);
    QObject::connect(new QShortcut(QKeySequence::Quit, window), &QShortcut::activated, qApp, &QApplication::quit);
}
}  // namespace

Desktop::Desktop(const Launch &config, TrayCallback handler, void *context)
    : launch(config), callback(handler), owner(context), options(Preferences::load(storage)),
      login(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation),
            QCoreApplication::applicationFilePath()),
      launcher(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation),
               QCoreApplication::applicationFilePath(), DesktopEntry::Launcher),
      events(config.endpoints) {
    clock.start();
    timer.setSingleShot(true);
    connect(&timer, &QTimer::timeout, this, [this] { dispatch(TrayTimer); });
    connect(&events, &Events::deviceChanged, this, [this] { dispatch(TrayDevice); });
    connect(&events, &Events::paused, this, [this](int source, bool paused) {
        dispatch(source, paused);
    });
    connect(&events, &Events::powerChanged, this, [this] {
        dispatch(TraySettings);
        if (settings) settings->render(reading, options, events.powerSaver());
    });
    configureMenu();
}

Desktop::~Desktop() {
    timer.stop();
    icon.hide();
    if (worker) worker->wait();  // Swift owns the pending sample until tray_run returns.
}

void Desktop::start() {
    watching = events.watch();
    render();
    icon.show();
    dispatch(TrayStart);
    if (!QSystemTrayIcon::isSystemTrayAvailable()) showPanel(false);
    if (!launch.mode.isEmpty()) Activate(launch.mode);
}

int Desktop::dispatch(int kind, int value) {
    const TrayOptions state{options.pace, options.saver || events.powerSaver(), options.alerts,
                            options.threshold, options.latched, uint64_t(clock.elapsed())};
    return callback(owner, kind, value, state);
}

void Desktop::schedule(int milliseconds) {
    timer.stop();
    if (milliseconds <= 0) return;
    timer.setTimerType(milliseconds <= 1000 ? Qt::PreciseTimer : Qt::CoarseTimer);
    timer.start(milliseconds);
}

bool Desktop::read(void (*sample)(void *), void *context) {
    if (worker) return false;
    worker.reset(QThread::create([sample, context] { sample(context); }));
    connect(worker.get(), &QThread::finished, this, [this] {
        worker->wait();
        worker.reset();
        dispatch(TrayComplete);
        refresh->setEnabled(!worker);
    }, Qt::QueuedConnection);
    worker->start();
    refresh->setEnabled(false);
    if (panel && panel->isVisible()) panel->render(reading, options, true, watching);
    return true;
}

void Desktop::publish(Reading sample) {
    reading = std::move(sample);
    render();
}

void Desktop::render() {
    const auto text = reading.summary();
    icon.setIcon(glyph(reading, options));
    icon.setToolTip(text);
    summary->setText(text);
    stamp->setVisible(!reading.checkedAt.isEmpty());
    stamp->setText("Last checked at " + reading.checkedAt);
    if (panel && panel->isVisible()) panel->render(reading, options, bool(worker), watching);
    if (settings && settings->isVisible()) settings->render(reading, options, events.powerSaver());
}

void Desktop::alert(bool latched, bool notify) {
    if (options.latched != latched) {
        options.latched = latched;
        storage.setValue("latched", latched);
    }
    if (!notify || reading.percent < 0 || !options.alerts) return;
    const auto title = QString("%1 · %2% remaining").arg(reading.modelOrError).arg(reading.percent);
    icon.showMessage(title, "Connect the USB cable to charge your mouse.", QSystemTrayIcon::Warning);
}

void Desktop::configureMenu() {
    // Desktop hosts can export ordinary actions through D-Bus but not custom widgets.
    summary = menu.addAction("ViperBar");
    summary->setEnabled(false);
    stamp = menu.addAction("");
    stamp->setEnabled(false);
    menu.addSeparator();
    refresh = menu.addAction("Refresh Now", this, [this] { dispatch(TrayRefresh); });
    menu.addAction("Settings…", this, &Desktop::showSettings);
    menu.addAction("About ViperBar", this, &Desktop::showAbout);
    menu.addSeparator();
    menu.addAction("Quit ViperBar", qApp, &QApplication::quit);
    icon.setContextMenu(&menu);
    connect(&icon, &QSystemTrayIcon::activated, this, [this](QSystemTrayIcon::ActivationReason why) {
        if (why == QSystemTrayIcon::Trigger) clicked();
    });
}

void Desktop::clicked() {
    const auto action = dispatch(TrayClick);
    if (action > 0) showPanel(true);
    else if (action < 0 && panel) panel->hide();
}

void Desktop::showPanel(bool floating) {
    if (!panel || panel->floating() != floating) {
        panel = std::make_unique<BatteryPanel>(floating);
        shortcuts(panel.get());
        connect(panel.get(), &BatteryPanel::refresh, this, [this] { dispatch(TrayRefresh); });
        connect(panel.get(), &BatteryPanel::settings, this, &Desktop::showSettings);
        connect(panel.get(), &BatteryPanel::about, this, &Desktop::showAbout);
        connect(panel.get(), &BatteryPanel::dismissed, this, [this] { dispatch(TrayDismiss); });
        connect(panel.get(), &QDialog::finished, this, [floating](int) {
            if (!floating && !QSystemTrayIcon::isSystemTrayAvailable()) QCoreApplication::quit();
        });
    }
    panel->render(reading, options, bool(worker), watching);
    panel->present(icon.geometry());
}

void Desktop::showSettings() {
    if (panel && panel->floating()) panel->hide();
    if (!settings) {
        settings = std::make_unique<Settings>(options, login, launcher);
        shortcuts(settings.get());
        connect(settings.get(), &Settings::changed, this, &Desktop::settingsChanged);
    }
    settings->render(reading, options, events.powerSaver());
    settings->showNormal();
    settings->raise();
    settings->activateWindow();
}

void Desktop::settingsChanged() {
    const auto previous = options;
    settings->apply(options);
    if (!options.alerts) options.latched = false;
    options.save(storage);
    if (previous.pace != options.pace || previous.saver != options.saver
        || previous.threshold != options.threshold || previous.alerts != options.alerts)
        dispatch(TraySettings);
    render();
}

void Desktop::showAbout() {
    if (panel && panel->floating()) panel->hide();
    if (!about) {
        about = std::make_unique<About>(launch.version, launch.links);
        shortcuts(about.get());
        connect(about.get(), &About::openLink, this, [this](const QUrl &url) {
            if (!QDesktopServices::openUrl(url))
                QMessageBox::information(about.get(), "ViperBar", "Could not open " + url.toDisplayString());
        });
    }
    about->showNormal();
    about->raise();
    about->activateWindow();
}

void Desktop::Activate(const QString &mode) {
    if (mode == "--settings") showSettings();
    else if (mode == "--about") showAbout();
    else if (mode.isEmpty()) {
        if (QSystemTrayIcon::isSystemTrayAvailable()) showSettings();
        else showPanel(false);
    }
}
}  // namespace viper
