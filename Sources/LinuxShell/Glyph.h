#pragma once
#include "Preferences.h"
#include <QIcon>

namespace viper {
struct Reading {
    int percent = -1;
    bool wired = false;
    int charging = -1;
    QString modelOrError = "Checking connection…";
    QString checkedAt;

    QString status() const;
    QString summary() const;
    QColor accent() const;
};

QIcon glyph(const Reading &reading, const Preferences &options, bool allowNumber = true);
}  // namespace viper
