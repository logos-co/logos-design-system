#include "ThemeStore.h"

#include <QColor>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonParseError>
#include <QLoggingCategory>
#include <QRegularExpression>
#include <QSet>
#include <QLinearGradient>
#include <QRadialGradient>
#include <QSettings>
#include <QtMath>

#include <algorithm>
#include <cmath>
#include <vector>

Q_LOGGING_CATEGORY(lcTheme, "logos.theme")

namespace {

constexpr int kFormatVersion = 1;
constexpr int kMaxLabelLength = 40;
constexpr int kMaxIdLength = 64;

const QStringList kBuiltinIds = { QStringLiteral("dark") };

// Dark, the built-in theme, and with it the colours a theme may set. Each is
// DarkTheme.qml's value, which tst_ThemeRegistry checks: hex plus alpha, so
// an alpha like 0.07 stays exact rather than rounding to 8 bits.
struct DarkColour { const char* token; const char* hex; double alpha; };
const DarkColour kDark[] = {
    { "background", "#171717", 1 },
    { "backgroundSecondary", "#262626", 1 },
    { "backgroundTertiary", "#1C1C1C", 1 },
    { "backgroundElevated", "#0E121B", 1 },
    { "backgroundMuted", "#808080", 0.07 },
    { "backgroundBlack", "#000000", 1 },
    { "backgroundInset", "#141414", 1 },
    { "backgroundButton", "#2F2F2F", 1 },
    { "surface", "#343434", 1 },
    { "surfaceRaised", "#232323", 1 },
    { "surfaceInteractiveHover", "#434343", 1 },
    { "surfaceRecessed", "#1F1F1F", 1 },
    { "surfaceContrast", "#595959", 1 },
    { "text", "#FFFFFF", 1 },
    { "textSecondary", "#A4A4A4", 1 },
    { "textSubtle", "#A9A9A9", 1 },
    { "textTertiary", "#969696", 1 },
    { "textPlaceholder", "#717784", 1 },
    { "textMuted", "#5C5C5C", 1 },
    { "border", "#434343", 1 },
    { "borderSecondary", "#2B303B", 1 },
    { "borderTertiary", "#969696", 1 },
    { "borderTertiaryMuted", "#969696", 0.2 },
    { "borderSubtle", "#333333", 1 },
    { "borderHairline", "#808080", 0.2 },
    { "borderGlyph", "#969696", 0.35 },
    { "borderInteractive", "#434343", 1 },
    { "borderDark", "#2F2F2F", 1 },
    { "borderStrong", "#515151", 1 },
    { "primary", "#ED7B58", 1 },
    { "primaryHover", "#F55702", 1 },
    { "primaryPressed", "#8F3C03", 1 },
    { "primarySoft", "#FFD5C0", 1 },
    { "primaryForeground", "#FFFFFF", 1 },
    { "success", "#49F563", 1 },
    { "successHover", "#6CCC93", 1 },
    { "successPressed", "#19C332", 1 },
    { "successBorder", "#49F563", 0.4 },
    { "error", "#FB3748", 1 },
    { "errorHover", "#FF736A", 1 },
    { "errorPressed", "#F44336", 1 },
    { "errorBorder", "#FB3748", 0.4 },
    { "warning", "#FEBC2E", 1 },
    { "warningHover", "#FFA726", 1 },
    { "warningBorder", "#FEBC2E", 0.4 },
    { "info", "#4A90E2", 1 },
    { "primaryBorder", "#ED7B58", 0.4 },
    { "notification", "#FB3748", 1 },
    { "accentOrange", "#ED7B58", 1 },
    { "accentOrangeMid", "#FF6F42", 1 },
    { "accentOrangeDeep", "#FF4911", 1 },
    { "accentBurntOrange", "#BF5104", 1 },
    { "accentYellowSoft", "#EEF083", 1 },
    { "hover", "#5C5C5C", 1 },
    { "pressed", "#262626", 1 },
    { "disabled", "#969696", 1 },
    { "focus", "#FF8800", 1 },
    { "glassOverlay", "#808080", 0.07 },
    { "glassStrong", "#808080", 0.3 },
    { "overlayDark", "#1C1C1C", 0.3 },
    { "overlayLight", "#FFFFFF", 0.06 },
    { "overlayOrange", "#FF8800", 0.3 },
    { "scrim", "#000000", 0.5 },
};

const QVariantMap& darkPalette()
{
    static const QVariantMap v = [] {
        QVariantMap m;
        for (const DarkColour& d : kDark) {
            QColor c(QLatin1String(d.hex));
            c.setAlphaF(d.alpha);
            m.insert(QLatin1String(d.token), c);
        }
        return m;
    }();
    return v;
}

const QStringList& paletteTokenList()
{
    static const QStringList v = [] {
        QStringList l;
        for (const DarkColour& d : kDark)
            l << QLatin1String(d.token);
        return l;
    }();
    return v;
}

// Spacing.qml's, Sizes.qml's and Typography.qml's numbers that don't depend on
// the view, for C++ (QSS, widgets), which tst_Metrics checks against the QML.
struct Metric { const char* token; int value; };
const Metric kMetrics[] = {
    { "spacing.tiny", 4 }, { "spacing.small", 8 }, { "spacing.medium", 12 },
    { "spacing.large", 16 }, { "spacing.xlarge", 20 }, { "spacing.xxlarge", 40 },
    { "spacing.radiusTiny", 2 }, { "spacing.radiusSmall", 4 }, { "spacing.radiusMedium", 6 },
    { "spacing.radiusLarge", 8 }, { "spacing.radiusXlarge", 16 }, { "spacing.radiusPill", 999 },
    { "size.controlXSmall", 24 }, { "size.controlSmall", 32 }, { "size.controlMedium", 36 },
    { "size.controlLarge", 40 }, { "size.controlXLarge", 44 },
    { "size.iconXSmall", 12 }, { "size.iconSmall", 16 }, { "size.iconMedium", 20 },
    { "size.borderWidth", 1 }, { "size.focusWidth", 2 }, { "size.touchTarget", 44 },
    { "typography.weightRegular", 400 }, { "typography.weightMedium", 500 },
    { "typography.weightBold", 700 },
    { "typography.subtitleText", 16 }, { "typography.primaryText", 14 },
    { "typography.secondaryText", 12 },
};

// Colours DarkTheme.qml derives from another one. A theme that sets the
// source but not the derived colour gets it re-derived, not dark's.
struct Derived { const char* token; const char* source; double alpha; };
const Derived kDerived[] = {
    { "primaryBorder", "primary", 0.4 },
    { "borderTertiaryMuted", "borderTertiary", 0.2 },
};

// WCAG relative luminance and contrast ratio, alpha ignored.
double luminance(const QColor& c)
{
    auto linear = [](double v) {
        return v <= 0.03928 ? v / 12.92 : std::pow((v + 0.055) / 1.055, 2.4);
    };
    return 0.2126 * linear(c.redF()) + 0.7152 * linear(c.greenF()) + 0.0722 * linear(c.blueF());
}

double contrast(const QColor& a, const QColor& b)
{
    const double la = luminance(a), lb = luminance(b);
    return (std::max(la, lb) + 0.05) / (std::min(la, lb) + 0.05);
}

// Black or white, whichever reads better on every one of `backgrounds`: the
// one whose worst contrast is higher.
QColor readableOn(const QList<QColor>& backgrounds)
{
    double black = 21, white = 21;
    for (const QColor& c : backgrounds) {
        black = std::min(black, contrast(c, Qt::black));
        white = std::min(white, contrast(c, Qt::white));
    }
    return black > white ? QColor(Qt::black) : QColor(Qt::white);
}

// As a theme writes it: "#RRGGBB", or with alpha "#RRGGBBAA".
QString cssName(const QColor& c)
{
    QString name = c.name(QColor::HexRgb).toUpper();
    if (c.alpha() < 255)
        name += QStringLiteral("%1").arg(c.alpha(), 2, 16, QLatin1Char('0')).toUpper();
    return name;
}

// "#RRGGBB" or "#RRGGBBAA" (CSS order; Qt's own string form is #AARRGGBB).
bool parseColor(const QString& s, QColor* out)
{
    static const QRegularExpression re(QStringLiteral("^#([0-9A-Fa-f]{6})([0-9A-Fa-f]{2})?$"));
    const auto m = re.match(s);
    if (!m.hasMatch())
        return false;
    QColor c(QLatin1Char('#') + m.captured(1));
    if (m.hasCaptured(2))
        c.setAlpha(m.captured(2).toInt(nullptr, 16));
    *out = c;
    return true;
}

// Names and authors can end up in text that opts in to markup, so markup
// characters are refused rather than escaped at every call site.
QString requireLabel(const QJsonObject& doc, const char* key, QStringList& errors)
{
    static const QRegularExpression unsafe(QStringLiteral("[<>&\\p{Cc}]"));
    const QJsonValue v = doc.value(QLatin1String(key));
    const QString s = v.toString().trimmed();
    if (!v.isString() || s.isEmpty())
        errors << QStringLiteral("'%1' must be a non-empty string").arg(QLatin1String(key));
    else if (s.size() > kMaxLabelLength)
        errors << QStringLiteral("'%1' is longer than %2 characters").arg(QLatin1String(key)).arg(kMaxLabelLength);
    else if (unsafe.match(s).hasMatch())
        errors << QStringLiteral("'%1' may not contain <, > or &").arg(QLatin1String(key));
    return s;
}

// Required fields: { id, name, author, mode }. Problems go to `errors`.
QVariantMap readIdentity(const QJsonObject& doc, QStringList& errors, QStringList& warnings)
{
    // A newer format still loads, reading only the keys this one knows.
    const QJsonValue fv = doc.value("formatVersion");
    const double raw = fv.toDouble();
    const int version = fv.isDouble() && raw >= 1 && raw <= 1000 && raw == std::floor(raw)
                        ? int(raw) : 0;
    if (version < 1)
        errors << QStringLiteral("'formatVersion' must be an integer >= 1");
    else if (version > kFormatVersion)
        warnings << QStringLiteral("made for a newer format (v%1); unknown keys ignored").arg(version);

    static const QRegularExpression idRe(QStringLiteral("^[a-z0-9_-]+(\\.[a-z0-9_-]+)+$"));
    const QString id = doc.value("id").toString();
    if (!idRe.match(id).hasMatch() || id.size() > kMaxIdLength)
        errors << QStringLiteral("'id' must look like <author>.<name> using [a-z0-9_-], max %1 chars").arg(kMaxIdLength);
    else if (kBuiltinIds.contains(id))
        errors << QStringLiteral("'id' %1 is reserved").arg(id);

    const QString name = requireLabel(doc, "name", errors);
    const QString author = requireLabel(doc, "author", errors);

    const QString mode = doc.value("mode").toString();
    if (mode != QLatin1String("dark") && mode != QLatin1String("light"))
        errors << QStringLiteral("'mode' must be \"dark\" or \"light\"");

    return { { "id", id }, { "name", name }, { "author", author }, { "mode", mode } };
}

// Valid colours by token, plus derived ones. A bad value for a known colour is
// an error when strict (installing), else dropped with a warning; unknown
// names are always warnings, so a newer theme still installs.
QVariantMap readPalette(const QJsonObject& doc, bool strict, QStringList& errors,
                        QStringList& warnings)
{
    QVariantMap palette;
    const QJsonValue pv = doc.value("palette");
    if (!pv.isUndefined() && !pv.isObject()) {
        if (strict)
            errors << QStringLiteral("'palette' is not an object");
        else
            warnings << QStringLiteral("'palette' is not an object; ignored");
    }
    const QJsonObject pobj = pv.toObject();
    const QStringList& tokens = paletteTokenList();
    for (auto it = pobj.begin(); it != pobj.end(); ++it) {
        if (!tokens.contains(it.key())) {
            warnings << QStringLiteral("unknown colour 'palette.%1' ignored").arg(it.key());
            continue;
        }
        QColor c;
        if (!it.value().isString() || !parseColor(it.value().toString(), &c)) {
            const QString msg = QStringLiteral("'palette.%1' is not #RRGGBB or #RRGGBBAA").arg(it.key());
            (strict ? errors : warnings) << (strict ? msg : msg + QStringLiteral("; ignored"));
            continue;
        }
        palette.insert(it.key(), c);
    }
    for (const Derived& d : kDerived) {
        const QString token = QLatin1String(d.token), source = QLatin1String(d.source);
        if (!palette.contains(token) && palette.contains(source)) {
            QColor c = palette.value(source).value<QColor>();
            c.setAlphaF(d.alpha);
            palette.insert(token, c);
        }
    }
    return palette;
}

bool readNumber(const QJsonValue& v, double* out)
{
    bool ok = v.isDouble();
    *out = ok ? v.toDouble() : v.isString() ? v.toString().toDouble(&ok) : 0;
    return ok && std::isfinite(*out);
}

double clamped(double v, double lo, double hi, const QString& at, QStringList& warnings)
{
    if (v >= lo && v <= hi)
        return v;
    warnings << QStringLiteral("'%1' %2 is outside %3 to %4; clamped").arg(at).arg(v).arg(lo).arg(hi);
    return std::clamp(v, lo, hi);
}

// One slot's gradient as { type, stops: [{ position, color }], angle } or
// { type, stops, center: [x, y], radius }; empty, with `problem` set, if it
// can't be drawn. Numbers out of range are clamped with a warning.
QVariantMap readGradient(const QJsonValue& value, const QString& at, QString* problem,
                         QStringList& warnings)
{
    const QJsonObject g = value.toObject();
    const QString type = g.value("type").toString();
    const QJsonArray raw = g.value("stops").toArray();
    if (!value.isObject())
        *problem = QStringLiteral("is not an object");
    else if (type != QLatin1String("linear") && type != QLatin1String("radial"))
        *problem = QStringLiteral("'type' must be \"linear\" or \"radial\"");
    else if (!g.value("stops").isArray() || raw.size() < Logos::ThemeStore::minGradientStops
             || raw.size() > Logos::ThemeStore::maxGradientStops)
        *problem = QStringLiteral("needs %1 to %2 stops")
                       .arg(Logos::ThemeStore::minGradientStops).arg(Logos::ThemeStore::maxGradientStops);
    if (!problem->isEmpty())
        return {};

    QVariantList stops;
    for (const QJsonValue& sv : raw) {
        const QJsonArray pair = sv.toArray();
        double position = 0;
        QColor c;
        if (pair.size() != 2 || !readNumber(pair.at(0), &position) || !pair.at(1).isString()
            || !parseColor(pair.at(1).toString(), &c)) {
            *problem = QStringLiteral("each stop must be [position, \"#RRGGBB\" or \"#RRGGBBAA\"]");
            return {};
        }
        stops << QVariantMap{ { "position", clamped(position, 0, 1, at + ".stops", warnings) },
                              { "color", c } };
    }
    std::stable_sort(stops.begin(), stops.end(), [](const QVariant& a, const QVariant& b) {
        return a.toMap().value("position").toDouble() < b.toMap().value("position").toDouble();
    });

    QVariantMap out{ { "type", type }, { "stops", stops } };
    if (type == QLatin1String("linear")) {
        double angle = 90;
        if (g.contains("angle") && !readNumber(g.value("angle"), &angle)) {
            *problem = QStringLiteral("'angle' must be a number of degrees");
            return {};
        }
        angle = std::fmod(angle, 360.0);
        out.insert("angle", angle < 0 ? angle + 360 : angle);
        return out;
    }
    const QJsonArray center = g.value("center").toArray();
    double cx = 0.5, cy = 0.5, radius = 1;
    if (g.contains("center") && (center.size() != 2 || !readNumber(center.at(0), &cx)
                                 || !readNumber(center.at(1), &cy))) {
        *problem = QStringLiteral("'center' must be [x, y]");
        return {};
    }
    if (g.contains("radius") && !readNumber(g.value("radius"), &radius)) {
        *problem = QStringLiteral("'radius' must be a number");
        return {};
    }
    out.insert("center", QVariantList{ clamped(cx, 0, 1, at + ".center", warnings),
                                       clamped(cy, 0, 1, at + ".center", warnings) });
    out.insert("radius", clamped(radius, 0.1, 3, at + ".radius", warnings));
    return out;
}

// The slots' gradients. Like colours: a gradient that can't be drawn is an
// error when strict, else dropped with a warning; an unknown slot is always a
// warning. They are the theme's own: none comes from Dark.
QVariantMap readGradients(const QJsonObject& doc, bool strict, QStringList& errors,
                          QStringList& warnings)
{
    QVariantMap gradients;
    const QJsonValue gv = doc.value("gradients");
    if (!gv.isUndefined() && !gv.isObject()) {
        if (strict)
            errors << QStringLiteral("'gradients' is not an object");
        else
            warnings << QStringLiteral("'gradients' is not an object; ignored");
    }
    const QJsonObject gobj = gv.toObject();
    for (auto it = gobj.begin(); it != gobj.end(); ++it) {
        const QString at = QStringLiteral("gradients.%1").arg(it.key());
        if (!Logos::ThemeStore::gradientSlots().contains(it.key())) {
            warnings << QStringLiteral("unknown slot '%1' ignored").arg(at);
            continue;
        }
        QString problem;
        const QVariantMap g = readGradient(it.value(), at, &problem, warnings);
        if (!problem.isEmpty()) {
            const QString msg = QStringLiteral("'%1' %2").arg(at, problem);
            (strict ? errors : warnings) << (strict ? msg : msg + QStringLiteral("; ignored"));
            continue;
        }
        gradients.insert(it.key(), g);
    }
    return gradients;
}

QColor resolved(const QVariantMap& palette, const QString& token)
{
    return (palette.contains(token) ? palette : darkPalette()).value(token).value<QColor>();
}

// `top` as drawn over `base`.
QColor over(const QColor& top, const QColor& base)
{
    const double a = top.alphaF(), b = base.alphaF() * (1 - a), out = a + b;
    if (out <= 0)
        return QColor(Qt::transparent);
    return QColor::fromRgbF((top.redF() * a + base.redF() * b) / out,
                            (top.greenF() * a + base.greenF() * b) / out,
                            (top.blueF() * a + base.blueF() * b) / out, out);
}

// What a translucent stop of `slot` shows beneath it: the palette's
// background, or for "primary" its primary over that.
QColor backingOf(const QString& slot, const QVariantMap& palette)
{
    const QColor page = resolved(palette, QStringLiteral("background"));
    return slot == QLatin1String("primary") ? over(resolved(palette, slot), page) : page;
}

// `gradient` as drawn: each stop over the slot's backing. QML and C++ both
// get these, so a translucent theme looks the same in both, over anything.
QVariantMap drawn(const QString& slot, QVariantMap gradient, const QVariantMap& palette)
{
    const QColor backing = backingOf(slot, palette);
    QVariantList stops;
    for (const QVariant& s : gradient.value("stops").toList()) {
        QVariantMap stop = s.toMap();
        stop.insert("color", over(stop.value("color").value<QColor>(), backing));
        stops << stop;
    }
    gradient.insert("stops", stops);
    return gradient;
}

// The colour `t` of the way from `a` to `b`, as a gradient draws it.
QColor mix(const QColor& a, const QColor& b, double t)
{
    return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * t,
                            a.greenF() + (b.greenF() - a.greenF()) * t,
                            a.blueF() + (b.blueF() - a.blueF()) * t,
                            a.alphaF() + (b.alphaF() - a.alphaF()) * t);
}

// A colour a slot's foreground is drawn on: `shown` as it shows, `named`
// as the theme writes it, for a warning.
struct Surface
{
    QColor shown;
    QColor named;
    bool gradient;
};

// What a slot's foreground colour is drawn on: the gradient as drawn, at its
// stops and between them; for "primary" also the palette's primary alone, as
// a checkbox fills with it.
QList<Surface> surfacesOf(const QString& slot, const QVariantMap& gradient,
                          const QVariantMap& palette)
{
    constexpr int samplesPerSegment = 16;
    const QVariantList named = gradient.value("stops").toList();
    const QVariantList shown = drawn(slot, gradient, palette).value("stops").toList();
    const auto colourAt = [](const QVariantList& stops, int i) {
        return stops.at(i).toMap().value("color").value<QColor>();
    };
    QList<Surface> out;
    for (int i = 0; i < shown.size(); ++i) {
        const QColor c = colourAt(shown, i), n = colourAt(named, i);
        out.append({ c, n, true });
        if (i + 1 == shown.size())
            break;
        const QColor next = colourAt(shown, i + 1), nextNamed = colourAt(named, i + 1);
        for (int k = 1; k < samplesPerSegment; ++k) {
            const double t = double(k) / samplesPerSegment;
            out.append({ mix(c, next, t), mix(n, nextNamed, t), true });
        }
    }
    if (slot == QLatin1String("primary")) {
        const QColor backing = backingOf(slot, palette);
        out.append({ backing, backing, false });
    }
    return out;
}

QList<QColor> coloursOf(const QList<Surface>& surfaces)
{
    QList<QColor> colours;
    for (const Surface& s : surfaces)
        colours << s.shown;
    return colours;
}

// LogosButton's hover and press over the primary gradient: the label's
// colour at 8%, black at 20%.
constexpr double kHoverTint = 0.08;
constexpr double kPressShade = 0.2;

// Where `fg` reads worst: on the gradient at rest, and with `states` as a
// hovered and a pressed LogosButton shows it; `flat` on the palette's primary.
struct Worst { double ratio = 21; QColor at; };
struct Readability { Worst rest, hovered, pressed, flat; };

Readability readabilityOf(const QColor& fg, const QList<Surface>& surfaces, bool states)
{
    const QColor hover = QColor::fromRgbF(fg.redF(), fg.greenF(), fg.blueF(), kHoverTint);
    const QColor press = QColor::fromRgbF(0, 0, 0, kPressShade);
    const auto check = [&fg](Worst& w, const QColor& shown, const QColor& named) {
        const double ratio = contrast(over(fg, shown), shown);
        if (ratio < w.ratio)
            w = { ratio, named };
    };
    Readability r;
    for (const Surface& s : surfaces) {
        if (!s.gradient) {
            check(r.flat, s.shown, s.named);
            continue;
        }
        check(r.rest, s.shown, s.named);
        if (states) {
            check(r.hovered, over(hover, s.shown), s.named);
            check(r.pressed, over(press, s.shown), s.named);
        }
    }
    return r;
}

// The primary gradient's label for a theme that doesn't set one: black or
// white, whichever reads better at rest, unless only the other one also
// stays at 3:1 on a hovered and a pressed button.
QColor labelOn(const QList<Surface>& surfaces)
{
    const QColor rest = readableOn(coloursOf(surfaces));
    const QColor other = rest == QColor(Qt::black) ? QColor(Qt::white) : QColor(Qt::black);
    const auto readsEverywhere = [&surfaces](const QColor& fg) {
        const Readability r = readabilityOf(fg, surfaces, true);
        return std::min({ r.rest.ratio, r.hovered.ratio, r.pressed.ratio, r.flat.ratio }) >= 3;
    };
    return !readsEverywhere(rest) && readsEverywhere(other) ? other : rest;
}

// A warning where a slot's foreground is hard to read, below 3:1, WCAG's
// minimum for large text and controls: at the gradient's worst point, and for
// "primary" on the palette's primary and when hovered or pressed.
void warnLowContrast(const QVariantMap& gradients, const QVariantMap& palette,
                     QStringList& warnings)
{
    for (auto it = gradients.cbegin(); it != gradients.cend(); ++it) {
        const QString on = Logos::ThemeStore::gradientForeground(it.key());
        const Readability r = readabilityOf(resolved(palette, on),
                                            surfacesOf(it.key(), it.value().toMap(), palette),
                                            it.key() == QLatin1String("primary"));
        if (r.flat.ratio < 3)
            warnings << QStringLiteral("'palette.%1' is hard to read on 'palette.primary' (%2:1)")
                            .arg(on).arg(r.flat.ratio, 0, 'f', 1);
        const auto warn = [&](const Worst& w, const QString& when) {
            warnings << QStringLiteral("'palette.%1' is hard to read on 'gradients.%2'%3 at %4 (%5:1)")
                            .arg(on, it.key(), when, cssName(w.at))
                            .arg(w.ratio, 0, 'f', 1);
        };
        if (r.rest.ratio < 3) {
            warn(r.rest, QString());
            continue;
        }
        if (r.hovered.ratio < 3)
            warn(r.hovered, QStringLiteral(" when hovered,"));
        if (r.pressed.ratio < 3)
            warn(r.pressed, QStringLiteral(" when pressed,"));
    }
}

// ===== Component styles =====
// What a theme's `components` may set, by kind of control (docs/themes.md).
// A colour's default is the palette colour the control draws with today, or
// "@key", another colour of the same group. ControlTokens.qml has the same
// defaults, which tst_ThemeComponents checks.
struct StyleColour { const char* key; const char* fallback; };
struct StyleGroup
{
    const char* kind;
    const char* variant;        // "" for the kind's own colours
    const char* gradientSlot;   // the slot that paints it instead, if any
    std::vector<StyleColour> colours;
};
const StyleGroup kStyleGroups[] = {
    { "button", "", "", { { "borderActive", "overlayOrange" } } },
    { "button", "primary", "primary", {
        { "background", "primary" }, { "backgroundHover", "primaryHover" },
        { "backgroundPressed", "primaryPressed" }, { "border", "@background" },
        { "text", "primaryForeground" } } },
    { "button", "secondary", "", {
        { "background", "backgroundSecondary" }, { "backgroundHover", "backgroundMuted" },
        { "backgroundPressed", "background" }, { "border", "border" }, { "text", "text" } } },
};
// The kinds whose corners and outline a theme may set, with the corner each
// has today (a metric); the outline's is size.borderWidth.
struct StyleShape { const char* kind; const char* radius; };
const StyleShape kStyleShapes[] = {
    { "button", "spacing.radiusXlarge" },
};
constexpr double kMaxRadius = 999;
constexpr double kMaxBorderWidth = 4;
// WCAG's minimum for text the size of a control's label.
constexpr double kLabelContrast = 4.5;

QStringList styleKinds()
{
    QStringList kinds;
    for (const StyleGroup& g : kStyleGroups)
        if (!kinds.contains(QLatin1String(g.kind)))
            kinds << QLatin1String(g.kind);
    for (const StyleShape& s : kStyleShapes)
        if (!kinds.contains(QLatin1String(s.kind)))
            kinds << QLatin1String(s.kind);
    return kinds;
}

const StyleGroup* styleGroup(const QString& kind, const QString& variant)
{
    for (const StyleGroup& g : kStyleGroups)
        if (kind == QLatin1String(g.kind) && variant == QLatin1String(g.variant))
            return &g;
    return nullptr;
}

QStringList styleKeys(const StyleGroup& g)
{
    QStringList keys;
    for (const StyleColour& c : g.colours)
        keys << QLatin1String(c.key);
    return keys;
}

// What the kind itself may hold: its own colours, and its variants' colours
// for all of them at once.
QStringList kindColours(const QString& kind)
{
    QStringList keys;
    for (const StyleGroup& g : kStyleGroups)
        if (kind == QLatin1String(g.kind))
            for (const StyleColour& c : g.colours)
                if (!keys.contains(QLatin1String(c.key)))
                    keys << QLatin1String(c.key);
    return keys;
}

bool hasShape(const QString& kind)
{
    for (const StyleShape& s : kStyleShapes)
        if (kind == QLatin1String(s.kind))
            return true;
    return false;
}

// "#RRGGBB[AA]", or the name of a palette colour to follow.
bool readStyleColour(const QJsonValue& v, QVariant* out)
{
    if (!v.isString())
        return false;
    QColor c;
    if (parseColor(v.toString(), &c)) {
        *out = c;
        return true;
    }
    if (paletteTokenList().contains(v.toString())) {
        *out = v.toString();
        return true;
    }
    return false;
}

// The theme's `components` as written: { kind: { radius, borderWidth,
// colour, variant: { colour } } }, a colour as a QColor or a palette colour's
// name. Like the palette: a bad value is an error when strict, else dropped
// with a warning; an unknown control or key is always a warning.
QVariantMap readComponents(const QJsonObject& doc, bool strict, QStringList& errors,
                           QStringList& warnings)
{
    const auto bad = [&](const QString& msg) {
        (strict ? errors : warnings) << (strict ? msg : msg + QStringLiteral("; ignored"));
    };
    const auto readColour = [&](const QJsonValue& v, const QString& at, QVariantMap& into,
                                const QString& key) {
        QVariant c;
        if (readStyleColour(v, &c))
            into.insert(key, c);
        else
            bad(QStringLiteral("'%1' is not #RRGGBB, #RRGGBBAA or a palette colour").arg(at));
    };
    QVariantMap out;
    const QJsonValue cv = doc.value("components");
    if (!cv.isUndefined() && !cv.isObject())
        bad(QStringLiteral("'components' is not an object"));
    const QJsonObject cobj = cv.toObject();
    for (auto k = cobj.begin(); k != cobj.end(); ++k) {
        const QString kind = k.key(), at = QStringLiteral("components.") + kind;
        if (!styleKinds().contains(kind)) {
            warnings << QStringLiteral("unknown control '%1' ignored").arg(at);
            continue;
        }
        if (!k.value().isObject()) {
            bad(QStringLiteral("'%1' is not an object").arg(at));
            continue;
        }
        QVariantMap own;
        const QJsonObject kobj = k.value().toObject();
        for (auto e = kobj.begin(); e != kobj.end(); ++e) {
            const QString key = e.key(), path = at + QLatin1Char('.') + key;
            const StyleGroup* variant = key.isEmpty() ? nullptr : styleGroup(kind, key);
            if (variant) {
                if (!e.value().isObject()) {
                    bad(QStringLiteral("'%1' is not an object").arg(path));
                    continue;
                }
                QVariantMap colours;
                const QJsonObject vobj = e.value().toObject();
                for (auto v = vobj.begin(); v != vobj.end(); ++v) {
                    const QString vpath = path + QLatin1Char('.') + v.key();
                    if (styleKeys(*variant).contains(v.key()))
                        readColour(v.value(), vpath, colours, v.key());
                    else
                        warnings << QStringLiteral("unknown key '%1' ignored").arg(vpath);
                }
                if (!colours.isEmpty())
                    own.insert(key, colours);
            } else if (hasShape(kind) && (key == QLatin1String("radius")
                                          || key == QLatin1String("borderWidth"))) {
                double n = 0;
                if (!readNumber(e.value(), &n)) {
                    bad(QStringLiteral("'%1' is not a number").arg(path));
                    continue;
                }
                own.insert(key, clamped(n, 0, key == QLatin1String("radius") ? kMaxRadius
                                                                              : kMaxBorderWidth,
                                        path, warnings));
            } else if (kindColours(kind).contains(key)) {
                readColour(e.value(), path, own, key);
            } else {
                warnings << QStringLiteral("unknown key '%1' ignored").arg(path);
            }
        }
        if (!own.isEmpty())
            out.insert(kind, own);
    }
    return out;
}

// A group's colour as the theme writes it: on its variant, else on its kind.
QVariant authoredIn(const StyleGroup& g, const QVariantMap& kind, const QString& key)
{
    const QVariantMap variant = kind.value(QLatin1String(g.variant)).toMap();
    if (*g.variant && variant.contains(key))
        return variant.value(key);
    return kind.value(key);
}

bool touched(const StyleGroup& g, const QVariantMap& kind)
{
    for (const StyleColour& c : g.colours)
        if (authoredIn(g, kind, QLatin1String(c.key)).isValid())
            return true;
    return false;
}

// A group's colours, filled in: what the theme sets, else the default. A
// background the theme sets brings a label that reads on it, and its hover
// and press (the label's tint and the press shade, as over a gradient),
// unless the theme sets them too or its gradient slot paints the group.
QVariantMap resolvedGroup(const StyleGroup& g, const QVariantMap& kind, const QVariantMap& palette,
                          bool painted)
{
    const auto colour = [&](const QVariant& v) {
        return v.typeId() == QMetaType::QString ? resolved(palette, v.toString()) : v.value<QColor>();
    };
    const QStringList keys = styleKeys(g);
    QVariantMap out;
    for (const QString& key : keys) {
        const QVariant v = authoredIn(g, kind, key);
        if (v.isValid())
            out.insert(key, colour(v));
    }
    if (out.contains("background") && !painted) {
        const QColor bg = out.value("background").value<QColor>();
        const QColor shown = over(bg, resolved(palette, QStringLiteral("background")));
        const QColor press = QColor::fromRgbF(0, 0, 0, kPressShade);
        if (keys.contains("text") && !out.contains("text"))
            out.insert("text", readableOn({ shown, over(press, shown) }));
        if (keys.contains("backgroundHover") && !out.contains("backgroundHover")) {
            const QColor fg = out.value("text").value<QColor>();
            out.insert("backgroundHover",
                       over(QColor::fromRgbF(fg.redF(), fg.greenF(), fg.blueF(), kHoverTint), bg));
        }
        if (keys.contains("backgroundPressed") && !out.contains("backgroundPressed"))
            out.insert("backgroundPressed", over(press, bg));
    }
    for (const StyleColour& c : g.colours)
        if (!out.contains(c.key) && c.fallback[0] != '@')
            out.insert(c.key, resolved(palette, QLatin1String(c.fallback)));
    for (const StyleColour& c : g.colours)
        if (!out.contains(c.key))
            out.insert(c.key, out.value(QLatin1String(c.fallback + 1)));
    return out;
}

// Only what the theme changes: a kind's corners and outline if it sets them,
// and every group it sets a colour in, filled in. The rest is the controls'
// own defaults (ControlTokens.qml).
QVariantMap resolvedComponents(const QVariantMap& own, const QVariantMap& palette,
                               const QVariantMap& gradients)
{
    QVariantMap out;
    for (auto k = own.cbegin(); k != own.cend(); ++k) {
        const QVariantMap mine = k.value().toMap();
        QVariantMap kind;
        for (const char* key : { "radius", "borderWidth" })
            if (mine.contains(QLatin1String(key)))
                kind.insert(QLatin1String(key), mine.value(QLatin1String(key)));
        for (const StyleGroup& g : kStyleGroups) {
            if (k.key() != QLatin1String(g.kind) || !touched(g, mine))
                continue;
            const QVariantMap colours = resolvedGroup(
                g, mine, palette, *g.gradientSlot && gradients.contains(QLatin1String(g.gradientSlot)));
            if (*g.variant)
                kind.insert(QLatin1String(g.variant), colours);
            else
                kind.insert(colours);
        }
        if (!kind.isEmpty())
            out.insert(k.key(), kind);
    }
    return out;
}

// Warnings for what a theme's styles can't do: a label under 4.5:1 on its
// background as shown over the page, hovered or pressed; over a gradient,
// under 3:1 as the gradient's own label is checked; a colour a gradient
// hides. Only where the theme set the label or that background.
void warnComponents(const QVariantMap& own, const QVariantMap& palette,
                    const QVariantMap& gradients, QStringList& warnings)
{
    const QVariantMap styles = resolvedComponents(own, palette, gradients);
    for (const StyleGroup& g : kStyleGroups) {
        const QVariantMap mine = own.value(QLatin1String(g.kind)).toMap();
        if (!touched(g, mine))
            continue;
        const QVariantMap kind = styles.value(QLatin1String(g.kind)).toMap();
        const QVariantMap colours = *g.variant ? kind.value(QLatin1String(g.variant)).toMap() : kind;
        const QString at = QStringLiteral("components.%1%2").arg(
            QLatin1String(g.kind), *g.variant ? QStringLiteral(".") + QLatin1String(g.variant) : QString());
        const bool painted = *g.gradientSlot && gradients.contains(QLatin1String(g.gradientSlot));
        if (painted) {
            const QString slot = QLatin1String(g.gradientSlot);
            const QVariantMap variant = mine.value(QLatin1String(g.variant)).toMap();
            for (const char* key : { "background", "backgroundHover", "backgroundPressed", "border" })
                if (variant.contains(QLatin1String(key)))
                    warnings << QStringLiteral("'%1.%2' doesn't show: 'gradients.%3' paints it")
                                    .arg(at, QLatin1String(key), slot);
            if (!authoredIn(g, mine, "text").isValid())
                continue;
            const Readability r = readabilityOf(colours.value("text").value<QColor>(),
                                                surfacesOf(slot, gradients.value(slot).toMap(), palette),
                                                true);
            const double worst = std::min({ r.rest.ratio, r.hovered.ratio, r.pressed.ratio });
            if (worst < 3)
                warnings << QStringLiteral("'%1.text' is hard to read on 'gradients.%2' (%3:1)")
                                .arg(at, slot).arg(worst, 0, 'f', 1);
            continue;
        }
        if (!colours.contains("text"))
            continue;
        const QColor text = colours.value("text").value<QColor>();
        const QColor page = resolved(palette, QStringLiteral("background"));
        // A label or background the theme sets is checked in every state.
        const bool all = authoredIn(g, mine, "text").isValid()
                         || authoredIn(g, mine, "background").isValid();
        const std::pair<const char*, const char*> states[] = {
            { "background", "" }, { "backgroundHover", " when hovered" },
            { "backgroundPressed", " when pressed" },
        };
        for (const auto& [key, when] : states) {
            if (!colours.contains(QLatin1String(key))
                || !(all || authoredIn(g, mine, QLatin1String(key)).isValid()))
                continue;
            const QColor bg = over(colours.value(QLatin1String(key)).value<QColor>(), page);
            const double ratio = contrast(over(text, bg), bg);
            if (ratio < kLabelContrast)
                warnings << QStringLiteral("'%1.text' is hard to read on its background%2 (%3:1)")
                                .arg(at, QLatin1String(when)).arg(ratio, 0, 'f', 1);
        }
    }
}

void warnUnknownKeys(const QJsonObject& doc, QStringList& warnings)
{
    static const QSet<QString> known = {
        "$schema", "formatVersion", "id", "name", "author", "mode", "palette", "gradients",
        "components",
    };
    static const QSet<QString> notApplied = { "spacing", "radius", "typography" };
    for (const QString& key : doc.keys()) {
        if (notApplied.contains(key))
            warnings << QStringLiteral("'%1' isn't supported yet; ignored").arg(key);
        else if (!known.contains(key))
            warnings << QStringLiteral("unknown key '%1' ignored").arg(key);
    }
}

const QString kChoiceKey = QStringLiteral("theme");
const QString kDensityKey = QStringLiteral("density");

// The parts a theme may paint with a gradient, and the colour drawn on each,
// which install checks against every stop.
struct GradientSlot { const char* slot; const char* foreground; };
const GradientSlot kGradientSlots[] = {
    { "background", "text" },
    { "primary", "primaryForeground" },
};

} // namespace

QStringList Logos::ThemeStore::gradientSlots()
{
    QStringList l;
    for (const GradientSlot& s : kGradientSlots)
        l << QLatin1String(s.slot);
    return l;
}

QString Logos::ThemeStore::gradientForeground(const QString& slot)
{
    for (const GradientSlot& s : kGradientSlots)
        if (slot == QLatin1String(s.slot))
            return QLatin1String(s.foreground);
    return {};
}

QVariantMap Logos::ThemeStore::gradients(const QString& id) const
{
    QVariantMap own;
    for (const QVariant& t : m_themes) {
        const QVariantMap theme = t.toMap();
        if (theme.value("id").toString() == id) {
            own = theme.value("gradients").toMap();
            break;
        }
    }
    if (own.isEmpty())
        return {};
    const QVariantMap colours = palette(id);
    QVariantMap out;
    for (auto it = own.cbegin(); it != own.cend(); ++it)
        out.insert(it.key(), drawn(it.key(), it.value().toMap(), colours));
    return out;
}

QVariantMap Logos::ThemeStore::components(const QString& id) const
{
    for (const QVariant& t : m_themes) {
        const QVariantMap theme = t.toMap();
        if (theme.value("id").toString() == id)
            return resolvedComponents(theme.value("components").toMap(), palette(id),
                                      theme.value("gradients").toMap());
    }
    return {};
}

QVariantMap Logos::ThemeStore::componentsOf(const QVariantMap& theme)
{
    QVariantMap full = darkPalette();
    const QVariantMap own = theme.value("palette").toMap();
    for (auto it = own.cbegin(); it != own.cend(); ++it)
        full.insert(it.key(), it.value());
    return resolvedComponents(theme.value("components").toMap(), full,
                              theme.value("gradients").toMap());
}

QVariantList Logos::ThemeStore::componentDefaults()
{
    QVariantList out;
    for (const StyleShape& s : kStyleShapes) {
        out << QVariantMap{ { "kind", s.kind }, { "variant", "" }, { "key", "radius" },
                            { "default", s.radius } };
        out << QVariantMap{ { "kind", s.kind }, { "variant", "" }, { "key", "borderWidth" },
                            { "default", "size.borderWidth" } };
    }
    for (const StyleGroup& g : kStyleGroups)
        for (const StyleColour& c : g.colours)
            out << QVariantMap{ { "kind", g.kind }, { "variant", g.variant }, { "key", c.key },
                                { "default", c.fallback } };
    return out;
}

QBrush Logos::ThemeStore::brush(const QString& slot, const QRectF& area, const QColor& fallback) const
{
    const QVariantMap g = m_gradients.value(slot).toMap();
    if (g.isEmpty() || area.isEmpty())
        return QBrush(fallback);
    QGradientStops stops;
    for (const QVariant& s : g.value("stops").toList()) {
        const QVariantMap stop = s.toMap();
        stops << QGradientStop(stop.value("position").toDouble(), stop.value("color").value<QColor>());
    }
    if (g.value("type") == QLatin1String("radial")) {
        const QVariantList c = g.value("center").toList();
        QRadialGradient radial(area.x() + c.value(0).toDouble() * area.width(),
                               area.y() + c.value(1).toDouble() * area.height(),
                               g.value("radius").toDouble() * std::max(area.width(), area.height()));
        radial.setStops(stops);
        return QBrush(radial);
    }
    // 0° runs left to right, 90° top to bottom (not CSS's angles), through the
    // centre and far enough to reach the corners.
    const double rad = qDegreesToRadians(g.value("angle").toDouble());
    const double half = (std::abs(area.width() * std::cos(rad)) + std::abs(area.height() * std::sin(rad))) / 2;
    const QPointF centre = area.center(), d(std::cos(rad) * half, std::sin(rad) * half);
    QLinearGradient linear(centre - d, centre + d);
    linear.setStops(stops);
    return QBrush(linear);
}

Logos::ThemeStore* Logos::ThemeStore::instance()
{
    static ThemeStore* store = new ThemeStore;   // lives for the process
    // A second copy of the design system in the process would have its own
    // store, and its views would stop following theme changes. Checked once an
    // application exists, which may be after the first call.
    static bool registered = false;
    if (!registered) {
        if (auto* app = QCoreApplication::instance()) {
            registered = true;
            const QVariant other = app->property("_logos_theme_store");
            if (other.isValid() && other.value<QObject*>() != store)
                qCCritical(lcTheme, "two copies of the Logos design system are linked into this "
                                    "process; link it once, or themes will not stay in step");
            else
                app->setProperty("_logos_theme_store", QVariant::fromValue<QObject*>(store));
        }
    }
    return store;
}

Logos::ThemeStore::ThemeStore()
    : m_saved(QStringLiteral("dark"))
    , m_palette(darkPalette())
{
}

void Logos::ThemeStore::settle(const QString& shownBefore)
{
    const QVariantMap paletteNow = palette(current());
    const QVariantMap gradientsNow = gradients(current());
    const QVariantMap componentsNow = components(current());
    const bool paletteMoved = paletteNow != m_palette;
    const bool gradientsMoved = gradientsNow != m_gradients;
    const bool componentsMoved = componentsNow != m_components;
    // All new before any signal, so a slot for one reads the others' new state.
    m_palette = paletteNow;
    m_gradients = gradientsNow;
    m_components = componentsNow;
    if (current() != shownBefore)
        emit currentChanged();
    if (paletteMoved)
        emit paletteChanged();
    if (gradientsMoved)
        emit gradientsChanged();
    if (componentsMoved)
        emit componentsChanged();
}

QVariantMap Logos::ThemeStore::palette(const QString& id) const
{
    QVariantMap resolved = darkPalette();
    for (const QVariant& t : m_themes) {
        const QVariantMap theme = t.toMap();
        if (theme.value("id").toString() != id)
            continue;
        const QVariantMap own = theme.value("palette").toMap();
        for (auto it = own.cbegin(); it != own.cend(); ++it)
            resolved.insert(it.key(), it.value());
        break;
    }
    return resolved;
}

void Logos::ThemeStore::setChoiceFile(const QString& path)
{
    if (path == m_choiceFile)
        return;
    const QString shownBefore = current();
    const QString densityBefore = density();
    const QString choiceBefore = densityChoice();
    m_choiceFile = path;
    if (path.isEmpty()) {
        m_saved = QStringLiteral("dark");
        m_density.clear();
    } else {
        const QSettings settings(path, QSettings::IniFormat);
        m_saved = settings.value(kChoiceKey, QStringLiteral("dark")).toString();
        m_density = settings.value(kDensityKey).toString();
    }
    settle(shownBefore);
    if (density() != densityBefore)
        emit densityChanged();
    if (densityChoice() != choiceBefore)
        emit densityChoiceChanged();
}

QStringList Logos::ThemeStore::paletteTokens()
{
    return paletteTokenList();
}

QStringList Logos::ThemeStore::metricTokens()
{
    QStringList l;
    for (const Metric& m : kMetrics)
        l << QLatin1String(m.token);
    return l;
}

int Logos::ThemeStore::metric(const QString& token)
{
    for (const Metric& m : kMetrics) {
        if (token == QLatin1String(m.token))
            return m.value;
    }
    qCWarning(lcTheme) << "unknown metric" << token;
    return 0;
}

void Logos::ThemeStore::addDirectory(const QString& dir)
{
    const QString clean = QDir::cleanPath(dir);
    if (!clean.isEmpty() && !m_dirs.contains(clean))
        m_dirs << clean;
    rescan();
}

QString Logos::ThemeStore::current() const
{
    return hasTheme(m_saved) ? m_saved : QStringLiteral("dark");
}

QString Logos::ThemeStore::directoryOf(const QString& id) const
{
    return m_sources.value(id);
}

bool Logos::ThemeStore::hasTheme(const QString& id) const
{
    if (kBuiltinIds.contains(id))
        return true;
    for (const QVariant& t : m_themes)
        if (t.toMap().value("id").toString() == id)
            return true;
    return false;
}

bool Logos::ThemeStore::setCurrent(const QString& id)
{
    if (!hasTheme(id))
        return false;
    const QString shownBefore = current();
    m_saved = id;
    if (!m_choiceFile.isEmpty()) {
        QSettings settings(m_choiceFile, QSettings::IniFormat);
        settings.setValue(kChoiceKey, id);
        settings.sync();
        // Still switched for this run; it just won't survive a restart.
        if (settings.status() != QSettings::NoError)
            qCWarning(lcTheme, "couldn't save the theme choice to %s", qPrintable(m_choiceFile));
    }
    settle(shownBefore);
    return true;
}

QStringList Logos::ThemeStore::densities()
{
    return { QStringLiteral("compact"), QStringLiteral("comfortable"), QStringLiteral("touch") };
}

QString Logos::ThemeStore::defaultDensity()
{
#if defined(Q_OS_ANDROID) || defined(Q_OS_IOS)
    return QStringLiteral("touch");
#else
    return QStringLiteral("comfortable");
#endif
}

QString Logos::ThemeStore::density() const
{
    // The saved value comes from a file anyone can edit.
    return densities().contains(m_density) ? m_density : defaultDensity();
}

QString Logos::ThemeStore::densityChoice() const
{
    return densities().contains(m_density) ? m_density : QString();
}

bool Logos::ThemeStore::setDensity(const QString& density)
{
    if (!density.isEmpty() && !densities().contains(density))
        return false;
    const QString shownBefore = this->density();
    const QString choiceBefore = densityChoice();
    m_density = density;
    if (!m_choiceFile.isEmpty()) {
        QSettings settings(m_choiceFile, QSettings::IniFormat);
        if (density.isEmpty())
            settings.remove(kDensityKey);
        else
            settings.setValue(kDensityKey, density);
        settings.sync();
        // Still applied for this run; it just won't survive a restart.
        if (settings.status() != QSettings::NoError)
            qCWarning(lcTheme, "couldn't save the density to %s", qPrintable(m_choiceFile));
    }
    if (this->density() != shownBefore)
        emit densityChanged();
    if (densityChoice() != choiceBefore)
        emit densityChoiceChanged();
    return true;
}

void Logos::ThemeStore::rescan()
{
    const QString shownBefore = current();
    QVariantList found;
    QHash<QString, QString> sources;
    for (const QString& root : std::as_const(m_dirs)) {
        const QDir dir(root);
        if (!dir.exists())
            continue;
        const auto entries = dir.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
        for (const QFileInfo& sub : entries) {
            const QFileInfo doc(sub.absoluteFilePath() + QStringLiteral("/theme.json"));
            // No symlinks: a theme may only read the file inside its own folder.
            if (sub.isSymLink() || doc.isSymLink() || !doc.isFile())
                continue;
            QFile f(doc.absoluteFilePath());
            if (doc.size() > maxDocumentBytes || !f.open(QIODevice::ReadOnly)) {
                qCWarning(lcTheme, "skipping %s (unreadable or larger than 64 KiB)",
                         qPrintable(doc.absoluteFilePath()));
                continue;
            }
            const QVariantMap result = parseDocument(f.read(maxDocumentBytes + 1));
            if (!result.value("ok").toBool()) {
                qCWarning(lcTheme, "rejected %s: %s", qPrintable(doc.absoluteFilePath()),
                         qPrintable(result.value("errors").toStringList().join(QStringLiteral("; "))));
                continue;
            }
            const QVariantMap theme = result.value("theme").toMap();
            const QString id = theme.value("id").toString();
            // <dir>/<id>/ only: installing and removing address a theme by id.
            if (sub.fileName() != id) {
                qCWarning(lcTheme, "skipping %s: its folder must be named after its id '%s'",
                         qPrintable(doc.absoluteFilePath()), qPrintable(id));
                continue;
            }
            if (sources.contains(id)) {
                qCWarning(lcTheme, "duplicate theme id '%s' at %s ignored",
                         qPrintable(id), qPrintable(doc.absoluteFilePath()));
                continue;
            }
            sources.insert(id, root);
            found << theme;
        }
    }

    m_themes = found;
    m_sources = sources;
    emit themesChanged();
    settle(shownBefore);
}

QVariantMap Logos::ThemeStore::parseDocument(const QByteArray& data, Validation validation)
{
    QStringList errors, warnings;
    auto result = [&](const QVariantMap& theme = {}) {
        return QVariantMap{
            { "ok", errors.isEmpty() }, { "errors", errors }, { "warnings", warnings },
            { "theme", errors.isEmpty() ? theme : QVariantMap{} },
        };
    };

    if (data.size() > maxDocumentBytes) {
        errors << QStringLiteral("document is larger than 64 KiB");
        return result();
    }
    QJsonParseError perr;
    const QJsonDocument jd = QJsonDocument::fromJson(data, &perr);
    if (perr.error != QJsonParseError::NoError)
        errors << QStringLiteral("invalid JSON: %1").arg(perr.errorString());
    else if (!jd.isObject())
        errors << QStringLiteral("document must be a JSON object");
    if (!errors.isEmpty())
        return result();

    const QJsonObject doc = jd.object();
    QVariantMap theme = readIdentity(doc, errors, warnings);
    warnUnknownKeys(doc, warnings);
    const bool strict = validation == Validation::Strict;
    QVariantMap palette = readPalette(doc, strict, errors, warnings);
    const QVariantMap gradients = readGradients(doc, strict, errors, warnings);
    const QVariantMap components = readComponents(doc, strict, errors, warnings);
    // Dark's white would be unreadable on a light primary, or a light end of
    // its gradient.
    if (!palette.contains("primaryForeground")) {
        if (gradients.contains("primary"))
            palette.insert("primaryForeground", labelOn(
                surfacesOf(QStringLiteral("primary"), gradients.value("primary").toMap(), palette)));
        else if (palette.contains("primary"))
            palette.insert("primaryForeground", readableOn({ palette.value("primary").value<QColor>() }));
    }
    warnLowContrast(gradients, palette, warnings);
    QVariantMap full = darkPalette();
    for (auto it = palette.cbegin(); it != palette.cend(); ++it)
        full.insert(it.key(), it.value());
    warnComponents(components, full, gradients, warnings);
    // Gaps are filled from Dark, which would be unreadable in a light theme.
    if (theme.value("mode") == QLatin1String("light")) {
        QStringList missing;
        for (const QString& token : paletteTokenList())
            if (!palette.contains(token))
                missing << token;
        if (!missing.isEmpty())
            errors << QStringLiteral("a light theme must set every colour; missing: %1")
                          .arg(missing.join(QStringLiteral(", ")));
    }
    theme.insert("palette", palette);
    theme.insert("gradients", gradients);
    theme.insert("components", components);
    return result(theme);
}
