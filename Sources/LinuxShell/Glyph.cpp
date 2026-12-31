#include "Glyph.h"
#include <QPainter>
#include <QPainterPath>

namespace viper {
QString Reading::status() const {
    if (percent < 0) return modelOrError;
    if (percent == 100) return "Full";
    if (charging < 0) return "Charge state unknown";
    return charging ? "Charging" : "On battery";
}

QString Reading::summary() const {
    if (percent < 0) return "ViperBar · " + modelOrError;
    return QString("%1 · %2% · %3 · %4").arg(modelOrError).arg(percent).arg(status(), wired ? "USB" : "Wireless");
}

QColor Reading::accent() const {
    if (percent < 0) return QColor("#8a979f");
    if (charging == 1 || percent == 100) return QColor("#13cb81");
    if (percent <= 20 && charging == 0) return QColor("#fa9936");
    return wired ? QColor("#ab83fa") : QColor("#36aafa");
}

namespace {
// Use the same small mouse silhouette and grip pattern as the Mac menu bar.
void mouse(QPainter &p, const Reading &r, const Preferences &options) {
    const QColor dark("#182025"), light("#f4f7f9");
    const auto ink = options.white ? dark : light;
    const auto accent = r.accent();
    QPainterPath body;
    body.moveTo(7.5, 1.65);
    body.cubicTo(5.7, 0.6, 2.3, 1.8, 2.6, 3.8);
    body.cubicTo(3.1, 8, 2.1, 8.6, 2.1, 11.6);
    body.cubicTo(2.1, 18.7, 12.9, 18.7, 12.9, 11.6);
    body.cubicTo(12.9, 8.6, 11.9, 8, 12.4, 3.8);
    body.cubicTo(12.7, 1.8, 9.3, 0.6, 7.5, 1.65);
    QLinearGradient surface(0, 1, 0, 17);
    surface.setColorAt(0, options.white ? light : QColor("#42484e"));
    surface.setColorAt(1, options.white ? QColor("#c9d1d7") : dark);
    p.setBrush(surface);
    p.setPen(QPen(ink, 1.12));
    p.drawPath(body);
    if (options.grips) {
        for (auto x : {3.25, 9.3}) {
            p.setPen(Qt::NoPen);
            p.setBrush(dark);
            p.drawRoundedRect(QRectF(x, 2.55, 2.45, 5.4), .85, .85);
            p.setPen(QPen(QColor("#9ba3a7"), .45));
            for (auto y : {3.9, 5.25, 6.6}) p.drawLine(QPointF(x + .45, y), QPointF(x + 2, y - .65));
        }
    }
    p.setPen(QPen(ink, .7));
    p.drawLine(QPointF(7.5, 1.7), QPointF(7.5, 9.4));
    p.setBrush(accent);
    p.drawRoundedRect(QRectF(6.5, 3.3, 2, 4.2), 1, 1);
    p.setPen(QPen(accent, 1.6, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    if (r.percent < 0) {
        if (!r.checkedAt.isEmpty()) {
            for (auto c : {light, dark}) {
                p.setPen(QPen(c, c == light ? 3.0 : 1.55, Qt::SolidLine, Qt::RoundCap));
                p.drawLine(QPointF(1.3, 1.4), QPointF(14.5, 16.7));
            }
        }
    } else if (r.percent == 100) {
        p.drawPolyline(QPolygonF{{13.5, 13}, {15.25, 15}, {19.1, 10.1}});
    } else if (r.charging == 1) {
        p.setPen(QPen(dark, .45));
        p.drawPolygon(QPolygonF{{19.3, 5.6}, {14.2, 11.7}, {16.9, 11.7},
                                {15.5, 17.1}, {19.6, 10.1}, {17.7, 10.1}});
    } else if (r.percent <= 20 && r.charging == 0) {
        p.drawLine(QPointF(16.6, 7), QPointF(16.6, 11));
        p.drawPoint(QPointF(16.6, 14.3));
    } else if (r.wired) {
        p.drawLine(QPointF(16.5, 6), QPointF(16.5, 14));
        p.drawRoundedRect(QRectF(15.1, 5.2, 2.8, 3.4), .5, .5);
    } else {
        for (auto radius : {2.35, 4.85})
            p.drawArc(QRectF(13.45 - radius, 6 - radius, 2 * radius, 2 * radius), -45 * 16, 90 * 16);
    }
}

void number(QPainter &p, int percent, QColor accent) {
    QFont font;
    font.setBold(true);
    font.setPixelSize(percent == 100 ? 10 : 14);
    const auto text = QString::number(percent);
    QPainterPath digits;
    digits.addText(0, 0, font, text);
    const auto bounds = digits.boundingRect();
    const double scale = qMin(17.5 / bounds.width(), 12.5 / bounds.height());
    p.setPen(QPen(accent, 1.7, Qt::SolidLine, Qt::RoundCap));
    p.drawLine(QPointF(4, 17), QPointF(16, 17));
    p.translate(10, 8);
    p.scale(scale, scale);
    p.translate(-bounds.center());
    p.setPen(QPen(QColor("#111820"), 1.55 / scale, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    p.drawPath(digits);
    p.fillPath(digits, Qt::white);
}
}  // namespace

QIcon glyph(const Reading &r, const Preferences &options, bool allowNumber) {
    QIcon result;
    for (auto size : {16, 22, 24, 32, 48, 64, 96}) {
        QPixmap image(size, size);
        image.fill(Qt::transparent);
        QPainter p(&image);
        p.setRenderHint(QPainter::Antialiasing);
        p.scale(size / 20., size / 20.);
        p.translate(0, 1);
        if (allowNumber && options.number && r.percent >= 0) number(p, r.percent, r.accent());
        else mouse(p, r, options);
        p.end();
        result.addPixmap(image);
    }
    return result;
}
}  // namespace viper
