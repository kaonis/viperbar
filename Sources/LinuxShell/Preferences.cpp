#include "Preferences.h"
#include <QDir>
#include <QFileInfo>
#include <QSaveFile>
#include <QSettings>
#include <utility>

namespace viper {
Preferences Preferences::load(const QSettings &settings) {
    Preferences p;
    const int minutes = settings.value("interval").toInt();
    if (minutes == 5 || minutes == 10 || minutes == 30) p.pace = minutes;
    const int threshold = settings.value("threshold").toInt();
    if (threshold >= 10 && threshold <= 30 && threshold % 5 == 0) p.threshold = threshold;
    p.white = settings.value("white").toBool();
    p.grips = settings.value("grips").toBool();
    p.number = settings.value("number").toBool();
    p.saver = settings.value("saver").toBool();
    p.alerts = settings.value("alerts").toBool();
    p.latched = p.alerts && settings.value("latched").toBool();
    return p;
}

void Preferences::save(QSettings &settings) const {
    settings.setValue("interval", pace);
    settings.setValue("threshold", threshold);
    settings.setValue("white", white);
    settings.setValue("grips", grips);
    settings.setValue("number", number);
    settings.setValue("saver", saver);
    settings.setValue("alerts", alerts);
    settings.setValue("latched", alerts && latched);
}

static const QByteArray marker = "X-ViperBar-Managed=true\n";

DesktopEntry::DesktopEntry(const QString &base, QString executable, Kind kind)
    : file(QDir(base).filePath(kind == Login ? "autostart/com.kaonis.ViperBar.desktop"
                                           : "applications/com.kaonis.ViperBar.desktop")),
      program(std::move(executable)) {}

QString DesktopEntry::execLine(QString path) {
    if (!QDir::isAbsolutePath(path) || path.contains('\n') || path.contains('\r')) return {};
    // The desktop-entry parser unescapes strings before parsing a quoted Exec argument.
    path.replace("\\", "\\\\\\\\");
    path.replace("\"", "\\\\\"");
    path.replace("$", "\\\\$");
    path.replace(QChar(0x60), QStringLiteral("\\\\") + QChar(0x60));
    path.replace("%", "%%");
    return "Exec=\"" + path + "\"";
}

bool DesktopEntry::managed() const {
    QFile existing(file);
    QFileInfo info(file);
    if (info.isSymLink() || !info.isFile() || !existing.open(QIODevice::ReadOnly)) return false;
    return existing.read(8192).contains('\n' + marker);
}

bool DesktopEntry::enabled() const {
    if (!managed()) return false;
    QFile entry(file);
    if (!entry.open(QIODevice::ReadOnly)) return false;
    const auto lines = entry.read(8192).split('\n');
    return lines.contains(execLine(program).toUtf8()) && !lines.contains("Hidden=true");
}

bool DesktopEntry::setEnabled(bool enable, QString &error) const {
    const QFileInfo info(file);
    const bool present = info.exists() || info.isSymLink();
    if (present && !managed()) {
        error = "Another application entry already exists. No changes were made.";
        return false;
    }
    if (!enable) {
        if (!present || QFile::remove(file)) return true;
        error = "Could not remove this ViperBar entry.";
        return false;
    }

    const auto exec = execLine(program);
    QSaveFile entry(file);
    const auto icon = QFileInfo(program).absolutePath() + "/ViperBar.png";
    const auto data = QByteArray("[Desktop Entry]\nType=Application\nName=ViperBar\nTerminal=false\n"
                                 "Comment=Check your mouse battery\nCategories=Utility;\n")
                      + marker + exec.toUtf8() + "\nIcon=" + icon.toUtf8().replace("\\", "\\\\") + '\n';
    if (exec.isEmpty() || !QDir().mkpath(info.absolutePath()) || !entry.open(QIODevice::WriteOnly)
        || entry.write(data) != data.size() || !entry.commit()) {
        error = "Could not save this entry. Check the destination directory.";
        return false;
    }
    return true;
}
}  // namespace viper
