#include "Views.h"
#include <QApplication>
#include <QCheckBox>
#include <QComboBox>
#include <QCursor>
#include <QDialogButtonBox>
#include <QDir>
#include <QFileInfo>
#include <QFormLayout>
#include <QGroupBox>
#include <QLabel>
#include <QProgressBar>
#include <QPushButton>
#include <QScreen>
#include <QShortcut>
#include <QSignalBlocker>
#include <QVBoxLayout>

namespace viper {
namespace {
QLabel *label(QString value = {}, int extra = 0, bool bold = false) {
    auto *text = new QLabel(value);
    text->setTextFormat(Qt::PlainText);
    auto font = text->font();
    if (extra) font.setPointSizeF(font.pointSizeF() + extra);
    font.setBold(bold);
    text->setFont(font);
    return text;
}

QPushButton *button(const QString &name, const QString &id) {
    auto *action = new QPushButton(name);
    action->setObjectName(id);
    action->setAutoDefault(false);
    action->setMinimumHeight(30);
    return action;
}

void addClose(QVBoxLayout *layout, QDialog *dialog) {
    auto *buttons = new QDialogButtonBox(QDialogButtonBox::Close);
    QObject::connect(buttons, &QDialogButtonBox::rejected, dialog, &QDialog::reject);
    layout->addWidget(buttons);
}
}  // namespace

BatteryPanel::BatteryPanel(bool floating) : popup(floating) {
    setWindowTitle("ViperBar");
    if (popup) setWindowFlags(Qt::Tool | Qt::FramelessWindowHint);
    setMinimumWidth(344);
    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(18, 16, 18, 16);
    layout->setSpacing(10);
    auto *top = new QHBoxLayout;
    top->addWidget(icon = label());
    top->addWidget(name = label({}, 1, true), 1);
    top->addWidget(link = label());
    layout->addLayout(top);
    auto *level = new QHBoxLayout;
    level->setSpacing(10);
    level->addWidget(amount = label({}, 17, true));
    level->addWidget(detail = label(), 1);
    detail->setWordWrap(true);
    detail->setObjectName("detail");
    amount->setObjectName("amount");
    layout->addLayout(level);
    layout->addWidget(bar = new QProgressBar);
    bar->setRange(0, 100);
    bar->setTextVisible(false);
    bar->setAccessibleName("Battery level");
    bar->setFixedHeight(7);
    layout->addWidget(stamp = label());
    layout->addWidget(hint = label("USB events unavailable. Use Refresh Now."));
    hint->setWordWrap(true);
    refreshButton = button("&Refresh Now", "refresh");
    refreshButton->setIcon(QIcon::fromTheme("view-refresh"));
    layout->addWidget(refreshButton);
    auto *actions = new QHBoxLayout;
    auto *preferences = button("&Settings…", "settings");
    auto *info = button("&About", "about");
    auto *quit = button("&Quit", "quit");
    actions->addWidget(preferences);
    actions->addWidget(info);
    actions->addWidget(quit);
    layout->addLayout(actions);
    connect(refreshButton, &QPushButton::clicked, this, &BatteryPanel::refresh);
    connect(new QShortcut(QKeySequence::Refresh, this), &QShortcut::activated, refreshButton, &QPushButton::click);
    connect(new QShortcut(QKeySequence::Preferences, this), &QShortcut::activated, this, &BatteryPanel::settings);
    connect(preferences, &QPushButton::clicked, this, &BatteryPanel::settings);
    connect(info, &QPushButton::clicked, this, &BatteryPanel::about);
    connect(quit, &QPushButton::clicked, qApp, &QApplication::quit);
}

void BatteryPanel::render(const Reading &r, const Preferences &p, bool reading, bool watching) {
    const bool ready = r.percent >= 0;
    icon->setPixmap(glyph(r, p, false).pixmap(32));
    name->setText(ready ? r.modelOrError : "ViperBar");
    link->setText(ready ? (r.wired ? "USB" : "Wireless") : "");
    amount->setVisible(ready);
    amount->setText(ready ? QString::number(r.percent) + "%" : "");
    detail->setText(r.status());
    bar->setVisible(ready);
    if (ready) {
        bar->setValue(r.percent);
        bar->setStyleSheet(QString("QProgressBar { border: 0; border-radius: 3px; background: palette(mid); }"
                                   "QProgressBar::chunk { border-radius: 3px; background: %1; }")
                               .arg(r.accent().name()));
    }
    stamp->setVisible(reading || !r.checkedAt.isEmpty());
    stamp->setText(reading ? "Checking…" : "Last checked at " + r.checkedAt);
    hint->setVisible(!watching);
    refreshButton->setEnabled(!reading);
    adjustSize();
}

void BatteryPanel::present(const QRect &tray) {
    adjustSize();
    if (popup) {
        const auto anchor = tray.isValid() ? tray.center() : QCursor::pos();
        auto *screen = QGuiApplication::screenAt(anchor);
        const auto area = (screen ? screen : QGuiApplication::primaryScreen())->availableGeometry();
        const int center = anchor.x() - width() / 2;
        const int below = anchor.y() + tray.height() / 2 + 6;
        const int above = anchor.y() - tray.height() / 2 - 6 - height();
        move(qBound(area.left(), center, qMax(area.left(), area.right() - width() + 1)),
             qBound(area.top(), below + height() <= area.bottom() ? below : above,
                    qMax(area.top(), area.bottom() - height() + 1)));
    }
    showNormal();
    raise();
    activateWindow();
}

void BatteryPanel::hideEvent(QHideEvent *event) {
    QDialog::hideEvent(event);
    if (popup) emit dismissed();
}

void BatteryPanel::changeEvent(QEvent *event) {
    QDialog::changeEvent(event);
    if (popup && event->type() == QEvent::ActivationChange && isVisible() && !isActiveWindow()) hide();
}

Settings::Settings(const Preferences &p, DesktopEntry &login, DesktopEntry &launcher) {
    setWindowTitle("ViperBar Settings");
    setMinimumWidth(410);
    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(16, 16, 16, 14);
    layout->setSpacing(14);
    auto *look = new QGroupBox("System tray");
    auto *form = new QVBoxLayout(look);
    form->setSizeConstraint(QLayout::SetMinimumSize);
    auto *row = new QWidget;
    row->setMinimumHeight(40);
    auto *appearance = new QHBoxLayout(row);
    appearance->setContentsMargins(0, 0, 0, 0);
    appearance->addWidget(label("Mouse color"));
    appearance->addWidget(preview = label());
    preview->setFixedSize(36, 36);
    preview->setObjectName("mousePreview");
    appearance->addWidget(shell = new QComboBox, 1);
    shell->addItems({"Black", "White"});
    shell->setCurrentIndex(p.white ? 1 : 0);
    shell->setAccessibleName("Mouse color");
    form->addWidget(row);
    form->addWidget(tapes = new QCheckBox("Show grip tapes"));
    tapes->setObjectName("tapes");
    tapes->setChecked(p.grips);
    form->addWidget(number = new QCheckBox("Show the battery number instead of the mouse"));
    number->setChecked(p.number);
    number->setObjectName("number");
    auto addEntry = [this, form](const QString &title, const QString &id, DesktopEntry &entry) {
        auto *toggle = new QCheckBox(title);
        toggle->setObjectName(id);
        toggle->setChecked(entry.enabled());
        form->addWidget(toggle);
        connect(toggle, &QCheckBox::toggled, this, [this, &entry, toggle](bool enabled) {
            QString reason;
            if (!entry.setEnabled(enabled, reason)) {
                const QSignalBlocker block(toggle);
                toggle->setChecked(entry.enabled());
            }
            error->setText(reason);
            error->setVisible(!reason.isEmpty());
        });
    };
    addEntry("Show in the applications menu", "launcher", launcher);
    addEntry("Open at login", "startup", login);
    layout->addWidget(look);
    layout->addWidget(error = label());
    error->setWordWrap(true);
    error->hide();

    auto *power = new QGroupBox("Energy");
    auto *schedule = new QFormLayout(power);
    interval = new QComboBox;
    for (int minutes : {5, 10, 30}) interval->addItem(QString("%1 minutes").arg(minutes), minutes);
    interval->setCurrentIndex(interval->findData(p.pace));
    schedule->addRow("Check battery every", interval);
    schedule->addRow(saver = new QCheckBox("Always double the intervals"));
    saver->setChecked(p.saver);
    schedule->addRow(energy = label());
    energy->setWordWrap(true);
    layout->addWidget(power);

    auto *notifications = new QGroupBox("Notifications");
    auto *low = new QFormLayout(notifications);
    low->addRow(alerts = new QCheckBox("Notify me when the battery is low"));
    alerts->setChecked(p.alerts);
    threshold = new QComboBox;
    for (int value = 10; value <= 30; value += 5) threshold->addItem(QString("%1%").arg(value), value);
    threshold->setCurrentIndex(threshold->findData(p.threshold));
    threshold->setEnabled(p.alerts);
    low->addRow("Alert at", threshold);
    auto *once = label("One alert per low battery cycle. Charging resets it.");
    once->setWordWrap(true);
    low->addRow(once);
    layout->addWidget(notifications);

    connect(alerts, &QCheckBox::toggled, threshold, &QComboBox::setEnabled);
    for (auto *toggle : {tapes, number, saver, alerts})
        connect(toggle, &QCheckBox::toggled, this, &Settings::changed);
    for (auto *choice : {shell, interval, threshold})
        connect(choice, &QComboBox::currentIndexChanged, this, &Settings::changed);
    addClose(layout, this);
}

void Settings::apply(Preferences &p) const {
    p.white = shell->currentIndex() == 1;
    p.grips = tapes->isChecked();
    p.number = number->isChecked();
    p.pace = interval->currentData().toInt();
    p.saver = saver->isChecked();
    p.alerts = alerts->isChecked();
    p.threshold = threshold->currentData().toInt();
}

void Settings::render(const Reading &r, const Preferences &p, bool systemSaver) {
    preview->setPixmap(glyph(r, p, false).pixmap(36));
    const auto scale = systemSaver || p.saver ? 2 : 1;
    const auto charging = qBound(2, p.pace / 3, 5);
    const auto note = systemSaver ? "System power saver is on. " : "";
    energy->setText(note + QString("Every %1 min on battery, %2 min while charging. "
                                   "Paused during sleep or when disconnected.")
                                .arg(p.pace * scale).arg(charging * scale));
    // Wrapped hints can make the platform's height-for-width estimate too small.
    setMinimumHeight(sizeHint().height());
}

About::About(const QString &version, const Links &links) {
    setWindowTitle("About ViperBar");
    setMinimumWidth(400);
    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(20, 18, 20, 16);
    layout->setSpacing(12);
    auto *icon = label();
    icon->setPixmap(QApplication::windowIcon().pixmap(68));
    layout->addWidget(icon, 0, Qt::AlignCenter);
    layout->addWidget(label("ViperBar", 9, true), 0, Qt::AlignCenter);
    layout->addWidget(label("Version " + version + " · GPL-3.0-only"), 0, Qt::AlignCenter);
    auto *support = new QGroupBox("Support ViperBar");
    auto *linksBox = new QVBoxLayout(support);
    auto *caption = label("A coffee helps me test more mice and receivers.");
    caption->setWordWrap(true);
    linksBox->addWidget(caption);
    auto *actions = new QHBoxLayout;
    auto add = [this](QHBoxLayout *row, const QString &title, const QString &id, const QUrl &url) {
        auto *item = button(title, id);
        item->setToolTip(url.toDisplayString());
        connect(item, &QPushButton::clicked, this, [this, url] { emit openLink(url); });
        row->addWidget(item);
    };
    add(actions, "GitHub Sponsors ↗", "sponsors", links.sponsors);
    add(actions, "Ko-fi ↗", "coffee", links.coffee);
    linksBox->addLayout(actions);
    layout->addWidget(support);
    auto *more = new QHBoxLayout;
    add(more, "GitHub", "github", links.project);
    add(more, "Issues", "issues", links.issues);
    add(more, "Privacy", "privacy", links.privacy);
    const auto dir = QCoreApplication::applicationDirPath();
    if (QFileInfo::exists(dir + "/ViperBar-source.zip"))
        add(more, "Source && license", "source", QUrl::fromLocalFile(dir));
    layout->addLayout(more);
    layout->addWidget(label("© 2026 kaonis · Independent of Razer"), 0, Qt::AlignCenter);
    addClose(layout, this);
}
}  // namespace viper
