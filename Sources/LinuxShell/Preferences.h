#pragma once
#include <QString>

class QSettings;

namespace viper {
struct Preferences {
    int pace = 10;
    int threshold = 20;
    bool white = false;
    bool grips = false;
    bool number = false;
    bool alerts = false;
    bool latched = false;
    bool saver = false;

    static Preferences load(const QSettings &storage);
    void save(QSettings &storage) const;
};

class DesktopEntry {
public:
    enum Kind { Login, Launcher };
    DesktopEntry(const QString &base, QString executable, Kind kind = Login);
    bool enabled() const;
    bool setEnabled(bool enable, QString &error) const;
    static QString execLine(QString path);

private:
    QString file, program;
    bool managed() const;
};
}  // namespace viper
