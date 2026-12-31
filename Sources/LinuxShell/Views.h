#pragma once
#include "Glyph.h"
#include <QDialog>
#include <QUrl>

class QLabel;
class QProgressBar;
class QPushButton;
class QCheckBox;
class QComboBox;

namespace viper {
struct Links {
    QUrl project, sponsors, coffee, issues, privacy;
};

class BatteryPanel final : public QDialog {
    Q_OBJECT
public:
    explicit BatteryPanel(bool floating);
    void present(const QRect &tray);
    void render(const Reading &, const Preferences &, bool reading, bool watching);
    bool floating() const { return popup; }
signals:
    void refresh();
    void settings();
    void about();
    void dismissed();
protected:
    void hideEvent(QHideEvent *) override;
    void changeEvent(QEvent *) override;
private:
    bool popup;
    QLabel *icon, *name, *link, *amount, *detail, *stamp, *hint;
    QProgressBar *bar;
    QPushButton *refreshButton;
};

class Settings final : public QDialog {
    Q_OBJECT
public:
    Settings(const Preferences &, DesktopEntry &login, DesktopEntry &launcher);
    void render(const Reading &, const Preferences &, bool systemSaver);
signals:
    void changed();
public:
    void apply(Preferences &) const;
private:
    QLabel *preview, *energy, *error;
    QComboBox *shell, *interval, *threshold;
    QCheckBox *tapes, *number, *alerts, *saver;
};

class About final : public QDialog {
    Q_OBJECT
public:
    About(const QString &version, const Links &);
signals:
    void openLink(const QUrl &);
};
}  // namespace viper
