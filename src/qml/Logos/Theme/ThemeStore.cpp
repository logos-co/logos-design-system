#include "ThemeStore.h"
#include "ThemeFiles.h"
#include "ThemeIcons.h"
#include "ThemePicture.h"

#include <QColor>
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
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
#include <QUrl>
#include <QtMath>

#include <algorithm>
#include <array>
#include <cmath>
#include <functional>
#include <vector>

Q_LOGGING_CATEGORY(lcTheme, "logos.theme")

namespace {

constexpr int kFormatVersion = 1;
constexpr int kMaxLabelLength = 40;
constexpr int kMaxIdLength = 64;

const QStringList kBuiltinIds = { QStringLiteral("dark") };
// Theme.qml's names for them: no other theme may take one.
const QStringList kBuiltinNames = { QStringLiteral("Dark") };
// Only Logos's own themes, not installed ones, may use these.
const QString kReservedAuthor = QStringLiteral("Logos");
const QString kReservedIdPrefix = QStringLiteral("logos.");

// Under kUnseen text can't be seen: installing fails, and an installed file
// loads with a warning. Under kHardToRead, WCAG's minimum for large text and
// controls, a gradient's or a control's label warns.
constexpr double kUnseen = 2;
constexpr double kHardToRead = 3;

// A host shows warnings and errors under its own heading: never more than
// this many, so a theme can't fill the screen with them.
constexpr int kMaxMessages = 20;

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

// How `fg` reads drawn on `bg`. A `bg` with alpha shows whatever is behind
// the window through it: the worst over any backdrop. Over black and over
// white it is darkest and lightest; every brightness between is reachable.
double readability(const QColor& fg, const QColor& bg)
{
    const auto on = [&fg](const QColor& b) { return contrast(over(fg, b), b); };
    if (bg.alpha() == 255)
        return on(bg);
    const QColor darkest = over(bg, Qt::black), lightest = over(bg, Qt::white);
    if (fg.alpha() == 255) {
        const double l = luminance(fg);
        return l >= luminance(darkest) && l <= luminance(lightest)
               ? 1 : std::min(on(darkest), on(lightest));
    }
    // Text with alpha changes with the backdrop too: greys a step apart.
    double worst = 21;
    for (int g = 0; g <= 256; g += 8)
        worst = std::min(worst, on(over(bg, QColor(std::min(g, 255), std::min(g, 255), std::min(g, 255)))));
    return worst;
}

// A ratio as a message shows it, rounded down: 2.96 is "2.9", not "3.0".
QString ratioText(double ratio)
{
    return QString::number(std::floor(ratio * 10) / 10, 'f', 1);
}

// Black or white, whichever reads better on every one of `backgrounds`: the
// one whose worst contrast is higher.
QColor readableOn(const QList<QColor>& backgrounds)
{
    double black = 21, white = 21;
    for (const QColor& c : backgrounds) {
        black = std::min(black, readability(Qt::black, c));
        white = std::min(white, readability(Qt::white, c));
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

// A name as it reads: compatibility-normalised (fullwidth to plain letters),
// case-folded, without spaces, joiners and variation selectors.
QString plainWords(const QString& s)
{
    static const QRegularExpression unseen(QStringLiteral(
        "[\\p{Z}\\x{200C}\\x{200D}\\x{FE00}-\\x{FE0F}\\x{E0100}-\\x{E01EF}]"));
    return s.normalized(QString::NormalizationForm_KC).remove(unseen).toCaseFolded();
}

// Names and authors can end up in text that opts in to markup, so markup
// characters are refused rather than escaped at every call site. So are
// control, direction-changing, line-breaking and blank-looking ones, which
// can make a name read as another; emoji and script joiners (U+200C, U+200D)
// stay.
QString requireLabel(const QJsonObject& doc, const char* key, QStringList& errors)
{
    // Also the code points Unicode keeps for invisible characters still to
    // come, which text shaping already draws as nothing.
    static const QRegularExpression unsafe(QStringLiteral(
        "[<>&\\p{Cc}\\p{Zl}\\p{Zp}\\x{034F}\\x{115F}\\x{1160}\\x{17B4}\\x{17B5}"
        "\\x{180B}-\\x{180F}\\x{2065}\\x{2800}\\x{3164}\\x{FFA0}\\x{FFF0}-\\x{FFF8}"
        "\\x{E0000}-\\x{E00FF}\\x{E01F0}-\\x{E0FFF}]|(?![\\x{200C}\\x{200D}])\\p{Cf}"));
    const QJsonValue v = doc.value(QLatin1String(key));
    const QString s = v.toString().trimmed();
    if (!v.isString() || s.isEmpty())
        errors << QStringLiteral("'%1' must be a non-empty string").arg(QLatin1String(key));
    else if (s.size() > kMaxLabelLength)
        errors << QStringLiteral("'%1' is longer than %2 characters").arg(QLatin1String(key)).arg(kMaxLabelLength);
    // A lone surrogate can't be matched, so it's checked apart.
    else if (!s.isValidUtf16() || unsafe.match(s).hasMatch())
        errors << QStringLiteral("'%1' may not contain <, > or &, or invisible or control characters")
                      .arg(QLatin1String(key));
    else if (plainWords(s).isEmpty())
        errors << QStringLiteral("'%1' must have a character that shows").arg(QLatin1String(key));
    return s;
}

// The same words, whatever the case, spacing or width (fullwidth letters),
// with joiners and variation selectors, which don't show on their own,
// left out.
bool sameWords(const QString& a, const QString& b)
{
    return plainWords(a) == plainWords(b);
}

// Required fields: { id, name, author, mode }. Problems go to `errors`.
// Strict (installing) also keeps Logos's id prefix and author for its own.
QVariantMap readIdentity(const QJsonObject& doc, bool strict, QStringList& errors,
                         QStringList& warnings)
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
    else if (kBuiltinIds.contains(id) || (strict && id.startsWith(kReservedIdPrefix)))
        errors << QStringLiteral("'id' %1 is reserved").arg(id);

    const QString name = requireLabel(doc, "name", errors);
    const QString author = requireLabel(doc, "author", errors);
    for (const QString& builtin : kBuiltinNames)
        if (sameWords(name, builtin))
            errors << QStringLiteral("'name' %1 is a built-in theme's").arg(builtin);
    if (strict && sameWords(author, kReservedAuthor))
        errors << QStringLiteral("'author' %1 is reserved").arg(kReservedAuthor);

    const QString mode = doc.value("mode").toString();
    if (mode != QLatin1String("dark") && mode != QLatin1String("light"))
        errors << QStringLiteral("'mode' must be \"dark\" or \"light\"");

    return { { "id", id }, { "name", name }, { "author", author }, { "mode", mode } };
}

// An unknown key as a warning names it: [A-Za-z0-9_$.-], others as '?', at
// most 32 of them, so a theme can't write words of its own into a host's UI.
QString shownKey(const QString& key)
{
    constexpr int kMax = 32;
    QString out;
    for (const QChar c : key.left(kMax)) {
        const bool plain = c.unicode() < 0x80 && (c.isLetterOrNumber() || c == u'_' || c == u'$'
                                                  || c == u'.' || c == u'-');
        out += plain ? c : QChar(u'?');
    }
    return key.size() > kMax ? out + QStringLiteral("...") : out;
}

// At most kMaxMessages, the last saying how many more there are.
QStringList capped(QStringList messages)
{
    if (messages.size() <= kMaxMessages)
        return messages;
    const qsizetype more = messages.size() - (kMaxMessages - 1);
    messages.resize(kMaxMessages - 1);
    messages << QStringLiteral("and %1 more").arg(more);
    return messages;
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
            warnings << QStringLiteral("unknown colour 'palette.%1' ignored").arg(shownKey(it.key()));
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
            warnings << QStringLiteral("unknown slot 'gradients.%1' ignored").arg(shownKey(it.key()));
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

// The slots' pictures (docs/themes.md, "Pictures"). Strict, a shared file:
// the image is inline, checked as far as it can be without decoding it.
// Else, installed or a theme folder made by hand: it is background.jpg
// beside theme.json, read only when shown. A picture that can't be used is
// an error when strict, else dropped with a warning.
QVariantMap readPictures(const QJsonObject& doc, bool strict, QStringList& errors,
                         QStringList& warnings)
{
    namespace Picture = Logos::ThemePicture;
    QVariantMap pictures;
    const auto refuse = [&](const QString& msg) {
        if (strict)
            errors << msg;
        else
            warnings << msg + QStringLiteral("; ignored");
    };
    const QJsonValue pv = doc.value("pictures");
    if (pv.isUndefined())
        return pictures;
    if (!pv.isObject()) {
        refuse(QStringLiteral("'pictures' is not an object"));
        return pictures;
    }
    static const QStringList known = { "image", "fit", "tint", "tintStrength", "sha256" };
    const QJsonObject pobj = pv.toObject();
    for (auto it = pobj.begin(); it != pobj.end(); ++it) {
        const QString at = QStringLiteral("pictures.%1").arg(it.key());
        if (it.key() != QLatin1String("background")) {
            warnings << QStringLiteral("unknown slot 'pictures.%1' ignored").arg(shownKey(it.key()));
            continue;
        }
        if (!it.value().isObject()) {
            refuse(QStringLiteral("'%1' is not an object").arg(at));
            continue;
        }
        const QJsonObject p = it.value().toObject();
        for (const QString& key : p.keys())
            if (!known.contains(key))
                warnings << QStringLiteral("unknown key '%1.%2' ignored").arg(at, shownKey(key));
        QVariantMap out{ { "fit", QStringLiteral("cover") } };
        if (p.contains("fit") && p.value("fit") != QJsonValue(QStringLiteral("cover")))
            warnings << QStringLiteral("'%1.fit' isn't supported yet except \"cover\"; \"cover\" is used").arg(at);
        if (p.contains("tint")) {
            QColor tint;
            if (!p.value("tint").isString() || !parseColor(p.value("tint").toString(), &tint)
                || tint.alpha() != 255) {
                refuse(QStringLiteral("'%1.tint' must be \"#RRGGBB\"").arg(at));
                continue;
            }
            out.insert("tint", tint);
        }
        double strength = 0;
        if (p.contains("tintStrength") && !readNumber(p.value("tintStrength"), &strength)) {
            refuse(QStringLiteral("'%1.tintStrength' must be a number from 0 to 1").arg(at));
            continue;
        }
        out.insert("tintStrength", clamped(strength, 0, 1, at + QStringLiteral(".tintStrength"), warnings));
        const QJsonValue image = p.value("image");
        if (!image.isString()) {
            refuse(QStringLiteral("'%1.image' is missing").arg(at));
            continue;
        }
        if (strict) {
            QByteArray format;
            QString problem;
            QSize size;
            const QByteArray bytes = Picture::fromDataUrl(image.toString(), &format, &problem);
            if (bytes.isEmpty() || !Picture::inspect(bytes, format, &size, &problem)) {
                errors << QStringLiteral("'%1.image' %2").arg(at, problem);
                continue;
            }
            out.insert("bytes", bytes);
            out.insert("format", format);
        } else {
            static const QRegularExpression hex(QStringLiteral("^[0-9a-f]{64}$"));
            const QString sha = p.value("sha256").toString();
            if (image.toString() != Picture::fileName) {
                warnings << QStringLiteral("'%1.image' must be \"%2\"; ignored").arg(at, Picture::fileName);
                continue;
            }
            if (p.contains("sha256") && !hex.match(sha).hasMatch()) {
                warnings << QStringLiteral("'%1.sha256' must be 64 hex digits; ignored").arg(at);
                continue;
            }
            out.insert("sha256", sha);
        }
        pictures.insert(it.key(), out);
    }
    return pictures;
}

// The icon pack (docs/themes.md, "Icons"): each SVG kept as plain shapes in
// the colour of the icon it replaces, written again. Strict, a shared file:
// an icon that can't be used, or draws nothing, is an error. Else it is
// dropped with a warning; an installed file is read again as if shared by
// hand, with no drawing.
QVariantMap readIcons(const QJsonObject& doc, bool strict, QStringList& errors,
                      QStringList& warnings)
{
    namespace Icons = Logos::ThemeIcons;
    QVariantMap icons;
    const auto refuse = [&](const QString& msg) {
        if (strict)
            errors << msg;
        else
            warnings << msg + QStringLiteral("; ignored");
    };
    const QJsonValue iv = doc.value("icons");
    if (iv.isUndefined())
        return icons;
    if (!iv.isObject()) {
        refuse(QStringLiteral("'icons' is not an object"));
        return icons;
    }
    const QJsonObject iobj = iv.toObject();
    for (auto it = iobj.begin(); it != iobj.end(); ++it) {
        const QString at = QStringLiteral("icons.%1").arg(shownKey(it.key()));
        if (Icons::fixedNames().contains(it.key())) {
            warnings << QStringLiteral("'%1' can't be replaced; ignored").arg(at);
            continue;
        }
        if (!Icons::names().contains(it.key())) {
            warnings << QStringLiteral("unknown icon '%1' ignored").arg(at);
            continue;
        }
        if (!it.value().isString()) {
            refuse(QStringLiteral("'%1' must be an SVG as a string").arg(at));
            continue;
        }
        QString problem;
        QStringList ignored;
        const QByteArray svg = Icons::sanitized(it.value().toString(), it.key(), &problem, &ignored);
        if (svg.isEmpty()) {
            refuse(QStringLiteral("'%1' %2").arg(at, problem));
            continue;
        }
        if (strict && !Icons::drawsSomething(svg)) {
            errors << QStringLiteral("'%1' draws nothing").arg(at);
            continue;
        }
        if (!ignored.isEmpty())
            warnings << QStringLiteral("'%1' isn't drawn with %2").arg(at, ignored.join(QStringLiteral(", ")));
        icons.insert(it.key(), svg);
    }
    return icons;
}

QColor resolved(const QVariantMap& palette, const QString& token)
{
    return (palette.contains(token) ? palette : darkPalette()).value(token).value<QColor>();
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

// What the page shows: its colour, then with a gradient each along it.
QList<QColor> pageColours(const QVariantMap& palette, const QVariantMap& gradients)
{
    const QString page = QStringLiteral("background");
    QList<QColor> out{ resolved(palette, page) };
    if (gradients.contains(page))
        out << coloursOf(surfacesOf(page, gradients.value(page).toMap(), palette));
    return out;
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
        const double ratio = readability(fg, shown);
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

// Where a slot's foreground is hard to read, to `warnings`, or to `low`
// where it can't be seen: at the gradient's worst point, and for "primary"
// on the palette's primary and when hovered or pressed.
void checkGradientContrast(const QVariantMap& gradients, const QVariantMap& palette,
                           QStringList& low, QStringList& warnings)
{
    for (auto it = gradients.cbegin(); it != gradients.cend(); ++it) {
        const QString on = Logos::ThemeStore::gradientForeground(it.key());
        const Readability r = readabilityOf(resolved(palette, on),
                                            surfacesOf(it.key(), it.value().toMap(), palette),
                                            it.key() == QLatin1String("primary"));
        const auto to = [&](double ratio) -> QStringList& { return ratio < kUnseen ? low : warnings; };
        if (r.flat.ratio < kHardToRead)
            to(r.flat.ratio) << QStringLiteral("'palette.%1' is hard to read on 'palette.primary' (%2:1)")
                                    .arg(on, ratioText(r.flat.ratio));
        const auto tell = [&](const Worst& w, const QString& when) {
            to(w.ratio) << QStringLiteral("'palette.%1' is hard to read on 'gradients.%2'%3 at %4 (%5:1)")
                               .arg(on, it.key(), when, cssName(w.at), ratioText(w.ratio));
        };
        // Hard to read at rest already says so; a state is then told only
        // where it can't be seen.
        const double worse = r.rest.ratio < kHardToRead ? kUnseen : kHardToRead;
        if (r.rest.ratio < kHardToRead)
            tell(r.rest, QString());
        if (r.hovered.ratio < worse)
            tell(r.hovered, QStringLiteral(" when hovered,"));
        if (r.pressed.ratio < worse)
            tell(r.pressed, QStringLiteral(" when pressed,"));
    }
}

// The text every view shows, on the surfaces it is on: under kUnseen a
// theme could hide every label, a host's settings and warnings included. To
// `low`.
// Labels on a gradient are checkGradientContrast's. textMuted and
// textPlaceholder are dim by design (Dark's are under 2:1 on some).
const char* const kPageText[] = {
    "text", "textSecondary", "textTertiary", "textSubtle", "error", "warning", "success", "info",
};
const char* const kPageSurfaces[] = {
    "background", "backgroundSecondary", "backgroundTertiary", "backgroundElevated",
    "backgroundInset", "backgroundButton", "surface", "surfaceRaised", "surfaceRecessed",
};

void checkPaletteContrast(const QVariantMap& palette, const QVariantMap& gradients,
                          QStringList& low)
{
    const QString page = QStringLiteral("background");
    // Each colour along the page's gradient, which a surface may lie on.
    QList<QColor> gradient;
    if (gradients.contains(page))
        gradient = coloursOf(surfacesOf(page, gradients.value(page).toMap(), palette));

    const auto check = [&](const QString& fg, const QString& on) {
        const QColor text = resolved(palette, fg), surface = resolved(palette, on);
        const bool isPage = on == page;
        const double flat = readability(text, isPage ? surface
                                                     : over(surface, resolved(palette, page)));
        if (flat < kUnseen) {
            low << QStringLiteral("'palette.%1' can't be seen on 'palette.%2' (%3:1)")
                       .arg(fg, on, ratioText(flat));
            return;
        }
        // The page's own text on its gradient is checkGradientContrast's.
        if (isPage && fg == QLatin1String("text"))
            return;
        double worst = 21;
        for (const QColor& g : std::as_const(gradient))
            worst = std::min(worst, readability(text, isPage ? g : over(surface, g)));
        const QString at = isPage ? QStringLiteral("gradients.background")
                                  : QStringLiteral("palette.%1' over 'gradients.background").arg(on);
        if (worst < kUnseen)
            low << QStringLiteral("'palette.%1' can't be seen on '%2' (%3:1)")
                       .arg(fg, at, ratioText(worst));
    };
    for (const char* on : kPageSurfaces)
        for (const char* fg : kPageText)
            check(QLatin1String(fg), QLatin1String(on));
    // A selected tab's label and other marks drawn on the page.
    check(QStringLiteral("primary"), page);
    // With a gradient, checkGradientContrast checks it on the palette's primary.
    if (!gradients.contains(QStringLiteral("primary")))
        check(QStringLiteral("primaryForeground"), QStringLiteral("primary"));
}

// ===== Component styles =====
// What a theme's `components` may set, by kind of control and variant
// (docs/themes.md): colours, and lengths within limits. A colour's default
// is the palette colour the control draws with today, that colour at an
// alpha ("primary:0.18"), "@key" (another colour of the group) or
// "#RRGGBBAA"; a length's is a metric or a number.
// ControlTokens.qml has the same defaults, which tst_ThemeComponents checks.
struct StyleKey
{
    const char* key;
    const char* fallback;
    double min = 0;
    double max = -1;    // a colour when < 0
    bool isLength() const { return max >= 0; }
};

StyleKey colour(const char* key, const char* fallback) { return { key, fallback }; }
StyleKey length(const char* key, const char* fallback, double max, double min = 0)
{
    return { key, fallback, min, max };
}
StyleKey corners(const char* fallback) { return length("radius", fallback, 999); }
StyleKey outline() { return length("borderWidth", "size.borderWidth", 4); }

// A label (text, an icon, a mark) drawn on one of the group's colours, or on
// the page for "". A surface the theme sets brings its label (black or
// white, whichever reads), unless the theme sets that too or `derives` is
// off; only on the label's first surface here. Its hover (the label at 8%
// over it) and press (black at 20%) follow it too, where named. What the
// theme sets is checked.
struct StyleLabel
{
    const char* label;
    const char* surface;
    double contrast;            // WCAG: 4.5 for text, 3 for icons and marks
    const char* hover = "";
    const char* pressed = "";
    bool derives = true;        // off for a second label kept apart from the first
    // What the surface is drawn over: "" the page, a palette colour, or "@key",
    // one of the group's colours (or its kind's, where the group has none).
    const char* under = "";
    bool layered = false;       // its hover and press are drawn over the surface, not instead
};
constexpr double kText = 4.5;
constexpr double kMark = 3;

struct StyleGroup
{
    const char* kind;
    const char* variant;                    // "" for the kind's own
    std::vector<StyleKey> keys;
    std::vector<StyleLabel> labels = {};
    std::vector<const char*> content = {};  // surfaces with an app's own content, in palette text
    const char* gradientSlot = "";          // a slot that paints the group instead
    std::vector<const char*> painted = {};  // the keys it hides then
    bool followsPage = false;               // painted only where the page is (LogosSurface.followsPage)
};

const std::vector<StyleGroup>& styleGroups()
{
    static const std::vector<StyleGroup> groups = {
        { "button", "", { corners("spacing.radiusXlarge"), outline(),
                          colour("borderActive", "overlayOrange") } },
        { "button", "primary",
          { colour("background", "primary"), colour("backgroundHover", "primaryHover"),
            colour("backgroundPressed", "primaryPressed"), colour("border", "@background"),
            colour("text", "primaryForeground") },
          { { "text", "background", kText, "backgroundHover", "backgroundPressed" } }, {},
          "primary", { "background", "backgroundHover", "backgroundPressed", "border" } },
        { "button", "secondary",
          { colour("background", "backgroundSecondary"), colour("backgroundHover", "backgroundMuted"),
            colour("backgroundPressed", "background"), colour("border", "border"),
            colour("text", "text") },
          { { "text", "background", kText, "backgroundHover", "backgroundPressed" } } },

        { "iconButton", "",
          { corners("spacing.radiusPill"), outline(), colour("background", "backgroundButton"),
            colour("backgroundHover", "backgroundMuted"), colour("backgroundPressed", "background"),
            colour("border", "borderStrong"), colour("borderActive", "overlayOrange"),
            colour("icon", "textTertiary") },
          { { "icon", "background", kMark, "backgroundHover", "backgroundPressed" } } },
        { "iconButton", "flat", { colour("icon", "textTertiary"), colour("iconActive", "text") },
          { { "icon", "", kMark }, { "iconActive", "", kMark } } },
        { "iconButton", "paginator",
          { corners("spacing.radiusLarge"), outline(), colour("background", "surfaceRecessed"),
            colour("backgroundPressed", "pressed"), colour("backgroundCurrent", "surfaceContrast"),
            colour("border", "borderStrong"), colour("borderActive", "overlayOrange"),
            colour("text", "textMuted"), colour("textCurrent", "backgroundBlack"), colour("icon", "text") },
          { { "text", "background", kText, "", "backgroundPressed" }, { "text", "", kText },
            { "textCurrent", "backgroundCurrent", kText }, { "icon", "", kMark },
            { "icon", "background", kMark } } },
        { "iconButton", "info",
          { colour("border", "borderGlyph"), colour("borderActive", "text"), colour("icon", "textMuted"),
            colour("iconActive", "text") },
          { { "icon", "", kMark }, { "iconActive", "", kMark } } },

        { "toolButton", "",
          { corners("spacing.radiusSmall"), colour("background", "#00000000"),
            colour("backgroundHover", "surface"), colour("backgroundPressed", "pressed"),
            colour("borderFocus", "overlayOrange"), colour("text", "text") },
          { { "text", "background", kText, "backgroundHover", "backgroundPressed" } } },

        { "field", "",
          { corners("spacing.radiusSmall"), outline(), colour("background", "backgroundSecondary"),
            colour("border", "backgroundElevated"), colour("borderFocus", "overlayOrange"),
            colour("text", "text"), colour("placeholder", "textTertiary") },
          { { "text", "background", kText }, { "placeholder", "background", kText, "", "", false } } },
        { "field", "textArea", { colour("border", "border"), colour("borderFocus", "primary") } },
        { "field", "spinBox",
          { colour("border", "border"), colour("button", "surface"), colour("buttonPressed", "pressed"),
            colour("buttonText", "text") },
          { { "buttonText", "button", kText, "", "buttonPressed", true, "@background" } } },

        { "search", "",
          { corners("spacing.radiusLarge"), outline(), colour("background", "background"),
            colour("border", "borderSubtle"), colour("borderFocus", "primary"),
            colour("icon", "textSecondary"), colour("text", "text"), colour("placeholder", "textTertiary") },
          { { "text", "background", kText }, { "icon", "background", kMark },
            { "placeholder", "background", kText, "", "", false } } },
        { "search", "flat",
          { colour("icon", "textSecondary"), colour("text", "text"), colour("placeholder", "textTertiary") },
          { { "text", "", kText }, { "icon", "", kMark }, { "placeholder", "", kText } } },

        { "combo", "",
          { corners("spacing.radiusSmall"), outline(), colour("background", "backgroundButton"),
            colour("backgroundPressed", "pressed"), colour("border", "border"),
            colour("borderFocus", "overlayOrange"), colour("text", "text"),
            colour("placeholder", "textTertiary") },
          { { "text", "background", kText, "", "backgroundPressed" },
            { "placeholder", "background", kText, "", "backgroundPressed", false } } },

        { "checkbox", "",
          { corners("spacing.radiusSmall"), outline(), colour("background", "surface"),
            colour("backgroundChecked", "primary"), colour("border", "border"),
            colour("borderFocus", "focus"), colour("mark", "primaryForeground"), colour("text", "text") },
          { { "mark", "backgroundChecked", kMark }, { "text", "", kText } } },
        { "radio", "",
          { outline(), colour("background", "surface"), colour("border", "border"),
            colour("borderFocus", "focus"), colour("mark", "primary"), colour("text", "text") },
          { { "mark", "background", kMark }, { "text", "", kText } } },
        { "switch", "",
          { corners("999"), outline(), colour("track", "surface"), colour("trackChecked", "primary"),
            colour("border", "border"), colour("borderFocus", "focus"), colour("handle", "text"),
            colour("handleChecked", "primaryForeground"), colour("text", "text") },
          { { "handle", "track", kMark }, { "handleChecked", "trackChecked", kMark }, { "text", "", kText } }, {},
          "primary", { "trackChecked" } },
        { "slider", "",
          { corners("spacing.radiusTiny"), colour("track", "backgroundSecondary"), colour("fill", "primary"),
            colour("handle", "@fill"), colour("handlePressed", "primaryPressed"),
            colour("handleBorder", "border"), colour("borderFocus", "overlayOrange") },
          {}, {}, "primary", { "fill" } },
        { "progressBar", "",
          { corners("999"), colour("track", "backgroundSecondary"), colour("fill", "primary") },
          {}, {}, "primary", { "fill" } },
        { "segmented", "",
          { corners("spacing.radiusPill"), outline(), colour("background", "surfaceRecessed"),
            colour("backgroundChecked", "surface"), colour("border", "border"),
            colour("borderFocus", "focus"), colour("text", "textSubtle"), colour("textChecked", "text"),
            colour("textHover", "text") },
          { { "text", "background", kText }, { "textChecked", "backgroundChecked", kText, "", "", true, "@background" },
            { "textHover", "background", kText } } },

        { "tab", "",
          { colour("text", "textTertiary"), colour("textChecked", "primary"), colour("indicator", "@textChecked"),
            colour("track", "borderHairline"), colour("borderFocus", "overlayOrange") },
          { { "text", "", kText }, { "textChecked", "", kText } } },
        { "listItem", "",
          { corners("0"), colour("background", "#00000000"), colour("backgroundHover", "hover"),
            colour("backgroundPressed", "pressed"), colour("backgroundSelected", "primary:0.18"),
            colour("text", "text"), colour("textSecondary", "textSecondary"),
            colour("textTertiary", "textTertiary"), colour("separator", "borderSubtle") },
          { { "text", "background", kText, "backgroundHover", "backgroundPressed" },
            { "text", "backgroundSelected", kText },
            { "textSecondary", "background", kText, "backgroundHover", "backgroundPressed", false },
            { "textSecondary", "backgroundSelected", kText, "", "", false },
            { "textTertiary", "background", kText, "backgroundHover", "backgroundPressed", false },
            { "textTertiary", "backgroundSelected", kText, "", "", false } } },
        { "menu", "",
          { corners("spacing.radiusSmall"), length("sheetRadius", "spacing.radiusXlarge", 999), outline(),
            colour("background", "backgroundSecondary"), colour("backgroundHover", "surface"),
            colour("border", "border"), colour("borderFocus", "overlayOrange"), colour("handle", "borderStrong"),
            colour("text", "text") },
          { { "text", "background", kText, "backgroundHover", "", true, "", true } } },
        { "table", "",
          { colour("headerBackground", "backgroundInset:0.6"), colour("headerText", "textSecondary"),
            colour("text", "text"), colour("grid", "borderTertiaryMuted"),
            colour("backgroundPressed", "pressed"), colour("backgroundSelected", "primary:0.18") },
          { { "headerText", "headerBackground", kText, "", "", true, "backgroundButton" },
            { "text", "", kText, "", "backgroundPressed" },
            { "text", "backgroundSelected", kText } } },

        { "card", "",
          { corners("spacing.radiusSmall"), outline(), colour("background", "surface"), colour("border", "border"),
            colour("shadow", "#00000000"), length("shadowBlur", "16", 64), length("shadowOffset", "4", 32) },
          {}, { "background" } },
        { "card", "groupBox",
          { colour("background", "#00000000"), colour("border", "border"), colour("text", "textSecondary") },
          { { "text", "background", kText } }, { "background" } },
        { "card", "tile",
          { corners("spacing.radiusMedium"), colour("background", "surface"),
            colour("backgroundHover", "surfaceInteractiveHover"), colour("backgroundPressed", "surfaceRaised"),
            colour("border", "borderSubtle"), colour("borderHover", "border"), colour("borderPressed", "borderStrong"),
            colour("text", "text"), colour("shadow", "#00000000"), length("shadowBlur", "16", 64),
            length("shadowOffset", "4", 32) },
          { { "text", "background", kText, "backgroundHover", "backgroundPressed" } } },
        { "card", "statCard",
          { corners("spacing.radiusLarge"), colour("background", "surfaceRaised"),
            colour("backgroundHover", "surfaceInteractiveHover"), colour("backgroundPressed", "surfaceRaised"),
            colour("border", "#00000000"), colour("text", "text"), colour("textSecondary", "textSecondary"),
            colour("textTertiary", "textTertiary"), colour("shadow", "#00000000"), length("shadowBlur", "16", 64),
            length("shadowOffset", "4", 32) },
          { { "text", "background", kText, "backgroundHover", "backgroundPressed" },
            { "textSecondary", "background", kText, "backgroundHover", "backgroundPressed", false },
            { "textTertiary", "background", kText, "backgroundHover", "backgroundPressed", false } } },
        { "dialog", "",
          { corners("spacing.radiusLarge"), length("sheetRadius", "spacing.radiusXlarge", 999), outline(),
            colour("background", "backgroundSecondary"), colour("border", "border"), colour("scrim", "scrim"),
            colour("handle", "borderStrong"), colour("separator", "borderSubtle"), colour("text", "text"),
            colour("textSecondary", "textSecondary") },
          { { "text", "background", kText }, { "textSecondary", "background", kText, "", "", false } },
          { "background" } },
        { "toolTip", "",
          { corners("spacing.radiusSmall"), colour("background", "backgroundSecondary"), colour("text", "text:0.6") },
          { { "text", "background", kText } } },

        { "navigation", "", { corners("spacing.radiusLarge"), colour("backgroundPressed", "pressed") } },
        { "navigation", "pageBar",
          { colour("background", "background"), colour("divider", "borderSubtle"),
            colour("dividerActive", "primary"), colour("icon", "textTertiary"), colour("text", "text"),
            colour("searchIcon", "textSecondary"), colour("placeholder", "textTertiary") },
          { { "icon", "background", kMark }, { "text", "background", kText }, { "searchIcon", "background", kMark },
            { "placeholder", "background", kText, "", "", false } }, {},
          "background", { "background" }, true },
        { "navigation", "sections",
          { colour("backgroundSelected", "backgroundButton"), colour("text", "textTertiary"),
            colour("textSelected", "text"), colour("textHover", "text"), colour("card", "surfaceRaised"),
            length("cardRadius", "spacing.radiusXlarge", 999) },
          { { "textSelected", "backgroundSelected", kText }, { "text", "", kText }, { "textHover", "", kText } },
          { "card" } },
        { "navigation", "wizard",
          { colour("step", "border"), colour("stepDone", "primary"), colour("text", "textTertiary"),
            colour("textCurrent", "text") },
          { { "text", "", kText }, { "textCurrent", "", kText } } },
    };
    return groups;
}

QStringList styleKinds()
{
    QStringList kinds;
    for (const StyleGroup& g : styleGroups())
        if (!kinds.contains(QLatin1String(g.kind)))
            kinds << QLatin1String(g.kind);
    return kinds;
}

// A variant's group; not the kind's own, which "" would name.
const StyleGroup* variantGroup(const QString& kind, const QString& variant)
{
    for (const StyleGroup& g : styleGroups())
        if (*g.variant && kind == QLatin1String(g.kind) && variant == QLatin1String(g.variant))
            return &g;
    return nullptr;
}

const StyleKey* keyIn(const StyleGroup& g, const QString& key)
{
    for (const StyleKey& k : g.keys)
        if (key == QLatin1String(k.key))
            return &k;
    return nullptr;
}

// A key the kind itself may hold: its own, or a variant's for all of them at
// once. A key has one type and range in a kind.
const StyleKey* kindKey(const QString& kind, const QString& key)
{
    for (const StyleGroup& g : styleGroups())
        if (kind == QLatin1String(g.kind))
            if (const StyleKey* k = keyIn(g, key))
                return k;
    return nullptr;
}

bool hides(const StyleGroup& g, const QString& key)
{
    for (const char* p : g.painted)
        if (key == QLatin1String(p))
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

// The theme's `components` as written: { kind: { key, variant: { key } } },
// a colour as a QColor or a palette colour's name, a length as a number.
// Like the palette: a bad value is an error when strict, else dropped with a
// warning; an unknown control or key is always a warning.
QVariantMap readComponents(const QJsonObject& doc, bool strict, QStringList& errors,
                           QStringList& warnings)
{
    const auto bad = [&](const QString& msg) {
        (strict ? errors : warnings) << (strict ? msg : msg + QStringLiteral("; ignored"));
    };
    const auto read = [&](const StyleKey& k, const QJsonValue& v, const QString& at,
                          QVariantMap& into) {
        if (k.isLength()) {
            double n = 0;
            if (readNumber(v, &n))
                into.insert(QLatin1String(k.key), clamped(n, k.min, k.max, at, warnings));
            else
                bad(QStringLiteral("'%1' is not a number").arg(at));
            return;
        }
        QVariant c;
        if (readStyleColour(v, &c))
            into.insert(QLatin1String(k.key), c);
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
            warnings << QStringLiteral("unknown control 'components.%1' ignored").arg(shownKey(kind));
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
            if (const StyleGroup* variant = variantGroup(kind, key)) {
                if (!e.value().isObject()) {
                    bad(QStringLiteral("'%1' is not an object").arg(path));
                    continue;
                }
                QVariantMap values;
                const QJsonObject vobj = e.value().toObject();
                for (auto v = vobj.begin(); v != vobj.end(); ++v) {
                    const QString vpath = path + QLatin1Char('.') + v.key();
                    if (const StyleKey* k = keyIn(*variant, v.key()))
                        read(*k, v.value(), vpath, values);
                    else
                        warnings << QStringLiteral("unknown key '%1.%2' ignored").arg(path, shownKey(v.key()));
                }
                if (!values.isEmpty())
                    own.insert(key, values);
            } else if (const StyleKey* k = kindKey(kind, key)) {
                read(*k, e.value(), path, own);
            } else {
                warnings << QStringLiteral("unknown key '%1.%2' ignored").arg(at, shownKey(key));
            }
        }
        if (!own.isEmpty())
            out.insert(kind, own);
    }
    return out;
}

// A group's key as the theme writes it: on its variant, else on its kind.
QVariant authoredIn(const StyleGroup& g, const QVariantMap& kind, const QString& key)
{
    const QVariantMap variant = kind.value(QLatin1String(g.variant)).toMap();
    if (*g.variant && variant.contains(key))
        return variant.value(key);
    return kind.value(key);
}

// Whether the theme sets one of the group's colours.
bool touched(const StyleGroup& g, const QVariantMap& kind)
{
    for (const StyleKey& k : g.keys)
        if (!k.isLength() && authoredIn(g, kind, QLatin1String(k.key)).isValid())
            return true;
    return false;
}

bool paintedIn(const StyleGroup& g, const QVariantMap& gradients)
{
    return *g.gradientSlot && gradients.contains(QLatin1String(g.gradientSlot));
}

// A key's colour as set, else its default, without what labels derive.
QColor plainColour(const StyleGroup& g, const QVariantMap& kind, const QVariantMap& palette,
                   const QString& key)
{
    const QVariant v = authoredIn(g, kind, key);
    if (v.isValid())
        return v.typeId() == QMetaType::QString ? resolved(palette, v.toString()) : v.value<QColor>();
    const QString fallback = QLatin1String(keyIn(g, key)->fallback);
    if (fallback.startsWith(QLatin1Char('@')))
        return plainColour(g, kind, palette, fallback.mid(1));
    QColor c;
    if (parseColor(fallback, &c))
        return c;
    const QStringList alpha = fallback.split(QLatin1Char(':'));
    c = resolved(palette, alpha.first());
    if (alpha.size() == 2)
        c.setAlphaF(alpha.last().toDouble());
    return c;
}

// The group whose colour "@key" names: this one, else its kind's own.
const StyleGroup* groupWith(const StyleGroup& g, const QString& key)
{
    if (keyIn(g, key))
        return &g;
    for (const StyleGroup& base : styleGroups())
        if (QLatin1String(base.kind) == QLatin1String(g.kind) && !*base.variant && keyIn(base, key))
            return &base;
    return nullptr;
}

// Whether the theme sets the colour a label's surface is drawn over (an
// "@key" under): a translucent surface, even one left alone, shows it.
bool underSet(const StyleGroup& g, const StyleLabel& l, const QVariantMap& kind)
{
    if (*l.under != '@')
        return false;
    const QString key = QLatin1String(l.under + 1);
    const StyleGroup* owner = groupWith(g, key);
    return owner && authoredIn(*owner, kind, key).isValid();
}

// What a label's surface is drawn over, as it shows (StyleLabel::under), at
// a point of the page that shows `page`.
QColor underOf(const StyleGroup& g, const StyleLabel& l, const QVariantMap& kind,
               const QVariantMap& palette, const QColor& page)
{
    const QString under = QLatin1String(l.under);
    if (under.isEmpty())
        return page;
    if (!under.startsWith(QLatin1Char('@')))
        return over(resolved(palette, under), page);
    const QString key = under.mid(1);
    return over(plainColour(*groupWith(g, key), kind, palette, key), page);
}

// A group as the theme sets it: its lengths, and if it sets a colour, all
// its colours, filled in from the labels (StyleLabel), else the defaults.
QVariantMap resolvedGroup(const StyleGroup& g, const QVariantMap& kind, const QVariantMap& palette,
                          bool painted, const QList<QColor>& pages)
{
    QVariantMap out;
    for (const StyleKey& k : g.keys) {
        const QVariant v = authoredIn(g, kind, QLatin1String(k.key));
        if (!v.isValid())
            continue;
        if (k.isLength())
            out.insert(QLatin1String(k.key), v);
        else
            out.insert(QLatin1String(k.key), v.typeId() == QMetaType::QString
                                                  ? resolved(palette, v.toString()) : v.value<QColor>());
    }
    if (!touched(g, kind))
        return out;
    // A colour as it ends up: set, else its default.
    const std::function<QColor(const QString&)> valueOf = [&](const QString& key) -> QColor {
        if (out.contains(key))
            return out.value(key).value<QColor>();
        const QString fallback = QLatin1String(keyIn(g, key)->fallback);
        if (fallback.startsWith(QLatin1Char('@')))
            return valueOf(fallback.mid(1));
        QColor c;
        if (parseColor(fallback, &c))
            return c;
        const QStringList alpha = fallback.split(QLatin1Char(':'));
        c = resolved(palette, alpha.first());
        if (alpha.size() == 2)
            c.setAlphaF(alpha.last().toDouble());
        return c;
    };
    const QColor press = QColor::fromRgbF(0, 0, 0, kPressShade);
    QStringList labelled;
    for (const StyleLabel& l : g.labels) {
        const bool first = !labelled.contains(QLatin1String(l.label));
        labelled << QLatin1String(l.label);
        if (!*l.surface || !out.contains(QLatin1String(l.surface))
            || (painted && hides(g, QLatin1String(l.surface))))
            continue;
        const QColor bg = out.value(QLatin1String(l.surface)).value<QColor>();
        if (first && l.derives && !out.contains(QLatin1String(l.label))) {
            // Read wherever the page shows it, pressed too where it can be.
            QList<QColor> shown;
            for (const QColor& page : pages) {
                shown << over(bg, underOf(g, l, kind, palette, page));
                if (*l.pressed)
                    shown << over(press, shown.last());
            }
            out.insert(QLatin1String(l.label), readableOn(shown));
        }
        if (*l.hover && !out.contains(QLatin1String(l.hover))) {
            const QColor fg = valueOf(QLatin1String(l.label));
            const QColor tint = QColor::fromRgbF(fg.redF(), fg.greenF(), fg.blueF(), kHoverTint);
            // A layered one is drawn over the surface, so it's the tint alone.
            out.insert(QLatin1String(l.hover), l.layered ? tint : over(tint, bg));
        }
        if (*l.pressed && !out.contains(QLatin1String(l.pressed)))
            out.insert(QLatin1String(l.pressed), over(press, bg));
    }
    for (const StyleKey& k : g.keys)
        if (!k.isLength())
            out.insert(QLatin1String(k.key), valueOf(QLatin1String(k.key)));
    return out;
}

// Only what the theme changes: each group it sets something in. The rest is
// the controls' own defaults (ControlTokens.qml).
QVariantMap resolvedComponents(const QVariantMap& own, const QVariantMap& palette,
                               const QVariantMap& gradients)
{
    const QList<QColor> pages = pageColours(palette, gradients);
    QVariantMap out;
    for (auto k = own.cbegin(); k != own.cend(); ++k) {
        const QVariantMap mine = k.value().toMap();
        QVariantMap kind;
        for (const StyleGroup& g : styleGroups()) {
            if (k.key() != QLatin1String(g.kind))
                continue;
            // One that follows the page shows its colour where the page is solid.
            const QVariantMap values = resolvedGroup(g, mine, palette,
                                                     paintedIn(g, gradients) && !g.followsPage,
                                                     g.followsPage ? pages.mid(0, 1) : pages);
            if (values.isEmpty())
                continue;
            if (*g.variant)
                kind.insert(QLatin1String(g.variant), values);
            else
                kind.insert(values);
        }
        if (!kind.isEmpty())
            out.insert(k.key(), kind);
    }
    return out;
}

// Warnings for what a theme's styles can't do: a label under its contrast
// (StyleLabel) on its surface as shown over the page, hovered or pressed;
// over a gradient, under 3:1 as the gradient's own label is checked; a
// colour a gradient hides. Only where the theme set the label or a surface.
// One under kUnseen goes to `low` instead.
void checkComponents(const QVariantMap& own, const QVariantMap& palette,
                     const QVariantMap& gradients, QStringList& low, QStringList& warnings)
{
    const QVariantMap styles = resolvedComponents(own, palette, gradients);
    const QList<QColor> pages = pageColours(palette, gradients);
    // Where a label reads worst, and whether that's on the page's gradient.
    struct Low { double ratio = 21; bool onGradient = false; };
    const auto lowest = [](const QList<QColor>& on, const std::function<double(const QColor&)>& ratioOn) {
        Low out;
        for (qsizetype i = 0; i < on.size(); ++i)
            if (const double ratio = ratioOn(on.at(i)); ratio < out.ratio)
                out = { ratio, i > 0 };
        return out;
    };
    const QString overGradient = QStringLiteral(" over 'gradients.background'");
    for (const StyleGroup& g : styleGroups()) {
        const QVariantMap mine = own.value(QLatin1String(g.kind)).toMap();
        // Checked where the theme sets one of its colours, or what one is drawn over.
        if (!touched(g, mine) && std::none_of(g.labels.begin(), g.labels.end(),
                                              [&](const StyleLabel& l) { return underSet(g, l, mine); }))
            continue;
        const QVariantMap kind = styles.value(QLatin1String(g.kind)).toMap();
        QVariantMap colours = *g.variant ? kind.value(QLatin1String(g.variant)).toMap() : kind;
        // One the theme leaves alone, checked for what's under it, draws its defaults.
        if (!touched(g, mine))
            for (const StyleKey& k : g.keys)
                if (!k.isLength())
                    colours.insert(QLatin1String(k.key), plainColour(g, mine, palette, QLatin1String(k.key)));
        const QString at = QStringLiteral("components.%1%2").arg(
            QLatin1String(g.kind), *g.variant ? QStringLiteral(".") + QLatin1String(g.variant) : QString());
        const bool painted = paintedIn(g, gradients);
        // One that follows the page shows its own colours where the page is solid.
        const QList<QColor> shownOn = g.followsPage ? pages.mid(0, 1) : pages;
        const QString slot = QLatin1String(g.gradientSlot);
        const auto set = [&](const char* key) { return *key && authoredIn(g, mine, QLatin1String(key)).isValid(); };
        // One that follows the page shows its colour where the page is solid.
        if (painted && !g.followsPage) {
            // A variant's own; one on the kind is for its other variants too.
            const QVariantMap where = *g.variant ? mine.value(QLatin1String(g.variant)).toMap() : mine;
            for (const char* key : g.painted) {
                if (!where.contains(QLatin1String(key)))
                    continue;
                // A key that follows it and isn't painted still shows it.
                QStringList shows;
                for (const StyleKey& k : g.keys)
                    if (QLatin1String(k.fallback) == QLatin1Char('@') + QLatin1String(key)
                        && !hides(g, QLatin1String(k.key)) && !set(k.key))
                        shows << QLatin1String(k.key);
                warnings << (shows.isEmpty()
                    ? QStringLiteral("'%1.%2' doesn't show: 'gradients.%3' paints it")
                          .arg(at, QLatin1String(key), slot)
                    : QStringLiteral("'%1.%2' shows only in '%4', which follows it: 'gradients.%3' paints the rest")
                          .arg(at, QLatin1String(key), slot, shows.join(QStringLiteral("', '"))));
            }
        }
        for (const StyleLabel& l : g.labels) {
            const QString label = QLatin1String(l.label);
            const QColor fg = colours.value(label).value<QColor>();
            if (painted && hides(g, QLatin1String(l.surface))) {
                // Where the page is solid, it's also on the colour: checked below.
                if (set(l.label) || (g.followsPage && set(l.surface))) {
                    const Readability r = readabilityOf(fg, surfacesOf(slot, gradients.value(slot).toMap(),
                                                                       palette), true);
                    // A hover or press only where the control draws one.
                    const double worst = std::min({ r.rest.ratio, *l.hover ? r.hovered.ratio : 21,
                                                    *l.pressed ? r.pressed.ratio : 21 });
                    if (worst < kHardToRead)
                        (worst < kUnseen ? low : warnings)
                            << QStringLiteral("'%1.%2' is hard to read on 'gradients.%3' (%4:1)")
                                   .arg(at, label, slot, ratioText(worst));
                }
                if (!g.followsPage)
                    continue;
            }
            // A label the theme sets or derives, a surface it sets, or what
            // that is drawn over, is checked in every state.
            const bool all = set(l.label) || set(l.surface) || underSet(g, l, mine)
                             || fg.rgba() != plainColour(g, {}, palette, label).rgba();
            const QString on = *l.surface ? QStringLiteral("its ") + QLatin1String(l.surface)
                                          : QStringLiteral("the page");
            const std::pair<const char*, const char*> states[] = {
                { l.surface, "" }, { l.hover, " when hovered" }, { l.pressed, " when pressed" },
            };
            for (const auto& [key, when] : states) {
                // At rest on the page; a hover or press only where there's one.
                if ((*when && !*key) || !(all || set(key)))
                    continue;
                const Low worst = lowest(shownOn, [&, key = key, when = when](const QColor& page) {
                    const QColor under = underOf(g, l, mine, palette, page);
                    const QColor surface = *l.surface
                        ? over(colours.value(QLatin1String(l.surface)).value<QColor>(), under) : under;
                    // A layered hover or press is over the surface, else in its place.
                    const QColor base = *when && l.layered ? surface : under;
                    return readability(fg, *key ? over(colours.value(QLatin1String(key)).value<QColor>(), base)
                                                : base);
                });
                const QString where = !worst.onGradient ? on
                                      : *l.surface ? on + overGradient
                                                   : QStringLiteral("'gradients.background'");
                if (worst.ratio < l.contrast)
                    (worst.ratio < kUnseen ? low : warnings)
                        << QStringLiteral("'%1.%2' is hard to read on %3%4 (%5:1)")
                                    .arg(at, label, where, QLatin1String(when), ratioText(worst.ratio));
            }
        }
        // An app's own text on it is the palette's.
        const QColor text = resolved(palette, QStringLiteral("text"));
        for (const char* key : g.content) {
            if (!set(key))
                continue;
            const QColor colour = colours.value(QLatin1String(key)).value<QColor>();
            const Low worst = lowest(shownOn, [&](const QColor& page) { return readability(text, over(colour, page)); });
            if (worst.ratio < kText)
                (worst.ratio < kUnseen ? low : warnings)
                    << QStringLiteral("an app's text is hard to read on '%1.%2'%3 ('palette.text', %4:1)")
                                .arg(at, QLatin1String(key), worst.onGradient ? overGradient : QString(),
                                     ratioText(worst.ratio));
        }
    }
}

// What a host shows over a picture behind the page, and how well each must
// read: `text` through `layer`, the see-through colours between it and the
// picture (transparent for none).
// `name` and `on` (what it is on, "" for the picture) for messages.
struct PictureLabel { QColor text; QColor layer; double ratio; QString name; QString on; };

// The page's text (kPageText) on the picture, on each see-through page
// surface and on each see-through content surface a theme sets; `primary`
// as on the page; and the labels of the styles that sit on the page or a
// see-through surface: what a theme sets as checkComponents() picks it, what
// it leaves alone (a whole style, or a state in one it sets) at the ratio
// its colour has as the page's text.
// Each at its ratio, or what it reads on `tint` where that's less.
QList<PictureLabel> pictureLabels(const QVariantMap& theme, const QColor& tint)
{
    QVariantMap palette = darkPalette();
    const QVariantMap own = theme.value("palette").toMap();
    for (auto it = own.cbegin(); it != own.cend(); ++it)
        palette.insert(it.key(), it.value());
    const QVariantMap gradients = theme.value("gradients").toMap();
    const QVariantMap components = theme.value("components").toMap();

    QList<PictureLabel> out;
    const auto add = [&](const QColor& text, const QColor& layer, double wanted, const QString& name,
                         const QString& on) {
        if (layer.alpha() == 255)
            return;
        const double ratio = std::min(wanted, readability(text, over(layer, tint)));
        for (PictureLabel& l : out)
            if (l.text.rgba() == text.rgba() && l.layer.rgba() == layer.rgba()) {
                l.ratio = std::max(l.ratio, ratio);
                return;
            }
        out.append({ text, layer, ratio, name, on });
    };
    const QColor none(Qt::transparent);
    const auto pageRatio = [&](const QColor& c) {
        double ratio = 0;
        for (const char* fg : kPageText)
            if (resolved(palette, QLatin1String(fg)).rgba() == c.rgba())
                ratio = std::max(ratio, qstrcmp(fg, "text") == 0 ? kText : kHardToRead);
        return ratio;
    };
    const auto addPageText = [&](const QColor& layer, const QString& on) {
        for (const char* fg : kPageText)
            add(resolved(palette, QLatin1String(fg)), layer, qstrcmp(fg, "text") == 0 ? kText : kHardToRead,
                QStringLiteral("'palette.%1'").arg(QLatin1String(fg)), on);
    };
    for (const char* on : kPageSurfaces) {
        // The picture is the page.
        const bool page = qstrcmp(on, "background") == 0;
        addPageText(page ? none : resolved(palette, QLatin1String(on)),
                    page ? QString() : QStringLiteral("'palette.%1'").arg(QLatin1String(on)));
    }
    add(resolved(palette, QStringLiteral("primary")), none, kUnseen, QStringLiteral("'palette.primary'"), {});

    const QVariantMap styles = resolvedComponents(components, palette, gradients);
    for (const StyleGroup& g : styleGroups()) {
        const QVariantMap mine = components.value(QLatin1String(g.kind)).toMap();
        const bool styled = touched(g, mine) || std::any_of(g.labels.begin(), g.labels.end(),
                                                            [&](const StyleLabel& l) { return underSet(g, l, mine); });
        const QVariantMap kind = styles.value(QLatin1String(g.kind)).toMap();
        QVariantMap colours = *g.variant ? kind.value(QLatin1String(g.variant)).toMap() : kind;
        if (!touched(g, mine))
            for (const StyleKey& k : g.keys)
                if (!k.isLength())
                    colours.insert(QLatin1String(k.key), plainColour(g, mine, palette, QLatin1String(k.key)));
        const auto colourOf = [&](const char* key) { return colours.value(QLatin1String(key)).value<QColor>(); };
        const auto set = [&](const char* key) { return *key && authoredIn(g, mine, QLatin1String(key)).isValid(); };
        const bool painted = paintedIn(g, gradients);
        const QString at = QStringLiteral("'components.%1%2.%3'").arg(
            QLatin1String(g.kind), *g.variant ? QStringLiteral(".") + QLatin1String(g.variant) : QString());
        for (const StyleLabel& l : g.labels) {
            // On a gradient instead; one that follows the page has its own colours too.
            if (painted && hides(g, QLatin1String(l.surface)) && !g.followsPage)
                continue;
            const QColor fg = colourOf(l.label);
            const bool all = set(l.label) || set(l.surface) || underSet(g, l, mine)
                             || fg.rgba() != plainColour(g, {}, palette, QLatin1String(l.label)).rgba();
            const QColor under = underOf(g, l, mine, palette, none);
            const QColor surface = *l.surface ? over(colourOf(l.surface), under) : under;
            const std::pair<const char*, bool> states[] = { { l.surface, false }, { l.hover, true },
                                                            { l.pressed, true } };
            for (const auto& [key, state] : states) {
                if (state && !*key)
                    continue;
                // What the theme styled at its style's ratio, as #99 checks
                // it; the rest at what its colour needs as the page's text.
                const double ratio = styled && (all || set(key)) ? l.contrast : pageRatio(fg);
                if (ratio <= 0)
                    continue;
                const QColor base = state && l.layered ? surface : under;
                add(fg, *key ? over(colourOf(key), base) : base, ratio, at.arg(QLatin1String(l.label)),
                    *key ? QStringLiteral("its %1").arg(QLatin1String(key)) : QString());
            }
        }
        // Apps draw any of the page's text there.
        for (const char* key : g.content)
            if (set(key))
                addPageText(colourOf(key), at.arg(QLatin1String(key)));
    }
    return out;
}

void warnUnknownKeys(const QJsonObject& doc, QStringList& warnings)
{
    static const QSet<QString> known = {
        "$schema", "formatVersion", "id", "name", "author", "mode", "palette", "gradients",
        "components", "pictures", "icons",
    };
    static const QSet<QString> notApplied = { "spacing", "radius", "typography" };
    for (const QString& key : doc.keys()) {
        if (notApplied.contains(key))
            warnings << QStringLiteral("'%1' isn't supported yet; ignored").arg(key);
        else if (!known.contains(key))
            warnings << QStringLiteral("unknown key '%1' ignored").arg(shownKey(key));
    }
}

// Whether QSettings may use the choice file: missing or a regular file, not
// a link it would write through, a FIFO it would wait on, or with a folder
// where its lock file goes, which would hang every save.
bool choiceFileUsable(const QString& path)
{
    const QFileInfo file(path), lock(path + QStringLiteral(".lock"));
    const bool fileOk = !Logos::ThemeFiles::isLink(file) && (!file.exists() || file.isFile());
    const bool lockOk = !Logos::ThemeFiles::isLink(lock) && (!lock.exists() || lock.isFile());
    if (!fileOk || !lockOk)
        qCWarning(lcTheme, "not using %s: it, or its .lock, isn't a plain file", qPrintable(path));
    return fileOk && lockOk;
}

// Light and High contrast ship inside the library, beside Dark (QML's own).
// Added before any host directory, so a file there with the same id can't
// replace one.
const QString kBuiltinDir = QStringLiteral(":/qt/qml/Logos/Theme/builtin");
// The order they are listed in, not by folder name; one missing here comes last.
const QStringList kBuiltinOrder = { QStringLiteral("logos.light"), QStringLiteral("logos.high-contrast") };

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
    for (const StyleGroup& g : styleGroups())
        for (const StyleKey& k : g.keys) {
            QVariantMap row{ { "kind", g.kind }, { "variant", g.variant }, { "key", k.key },
                             { "type", k.isLength() ? "length" : "colour" }, { "default", k.fallback } };
            if (k.isLength()) {
                row.insert("min", k.min);
                row.insert("max", k.max);
            }
            out << row;
        }
    return out;
}

QStringList Logos::ThemeStore::componentTableProblems()
{
    QStringList problems;
    const QStringList palette = paletteTokenList();
    for (const StyleGroup& g : styleGroups()) {
        const QString at = QStringLiteral("%1.%2").arg(QLatin1String(g.kind), QLatin1String(g.variant));
        const auto isColour = [&](const char* key) {
            const StyleKey* k = keyIn(g, QLatin1String(key));
            return k && !k->isLength();
        };
        if (*g.variant && kindKey(QLatin1String(g.kind), QLatin1String(g.variant)))
            problems << at + QStringLiteral(": a variant named like a key");
        for (const StyleKey& k : g.keys) {
            const StyleKey* first = kindKey(QLatin1String(g.kind), QLatin1String(k.key));
            if (first->isLength() != k.isLength() || first->min != k.min || first->max != k.max)
                problems << at + QStringLiteral(".%1: typed unlike elsewhere in its kind").arg(k.key);
            const QString fallback = QLatin1String(k.fallback);
            QColor c;
            bool number = false;
            const double n = fallback.toDouble(&number);
            const QStringList alpha = fallback.split(QLatin1Char(':'));
            bool alphaOk = false;
            const double a = alpha.size() == 2 ? alpha.last().toDouble(&alphaOk) : 0;
            const bool fine = k.isLength()
                ? metricTokens().contains(fallback) || (number && n >= k.min && n <= k.max)
                : fallback.startsWith(QLatin1Char('@')) ? isColour(k.fallback + 1)
                : parseColor(fallback, &c) || palette.contains(fallback)
                  || (alphaOk && a >= 0 && a <= 1 && palette.contains(alpha.first()));
            if (!fine)
                problems << at + QStringLiteral(".%1: bad default '%2'").arg(k.key, fallback);
        }
        for (const StyleKey& k : g.keys) {
            // More hops than keys is a loop.
            QString f = QLatin1String(k.fallback);
            for (size_t i = 0; f.startsWith(QLatin1Char('@')) && i <= g.keys.size(); ++i) {
                const StyleKey* next = keyIn(g, f.mid(1));
                f = next ? QLatin1String(next->fallback) : QString();
            }
            if (f.startsWith(QLatin1Char('@')))
                problems << at + QStringLiteral(".%1: its '@' defaults loop").arg(k.key);
        }
        for (const StyleLabel& l : g.labels) {
            for (const char* key : { l.label, l.surface, l.hover, l.pressed })
                if ((*key || key == l.label) && !isColour(key))
                    problems << at + QStringLiteral(": label key '%1' isn't a colour of it").arg(key);
            const QString under = QLatin1String(l.under);
            if (under.startsWith(QLatin1Char('@'))) {
                const StyleGroup* base = groupWith(g, under.mid(1));
                if (!base || keyIn(*base, under.mid(1))->isLength())
                    problems << at + QStringLiteral(": '%1' isn't a colour of it or its kind").arg(under);
            } else if (!under.isEmpty() && !palette.contains(under)) {
                problems << at + QStringLiteral(": '%1' isn't a palette colour").arg(under);
            }
        }
        for (const char* key : g.painted)
            if (!isColour(key))
                problems << at + QStringLiteral(": painted key '%1' isn't a colour of it").arg(key);
        for (const char* key : g.content)
            if (!isColour(key))
                problems << at + QStringLiteral(": content key '%1' isn't a colour of it").arg(key);
        if (g.followsPage && !*g.gradientSlot)
            problems << at + QStringLiteral(": follows the page but has no gradient slot");
    }
    return problems;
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
    : m_dirs{ kBuiltinDir }
    , m_saved(QStringLiteral("dark"))
    , m_palette(darkPalette())
{
    rescan();
}

void Logos::ThemeStore::settle(const QString& shownBefore)
{
    const QVariantMap paletteNow = palette(current());
    const QVariantMap gradientsNow = gradients(current());
    const QVariantMap componentsNow = components(current());
    const QVariantMap iconsNow = icons(current());
    const bool paletteMoved = paletteNow != m_palette;
    const bool gradientsMoved = gradientsNow != m_gradients;
    const bool componentsMoved = componentsNow != m_components;
    const bool iconsMoved = iconsNow != m_currentIcons;
    // All new before any signal, so a slot for one reads the others' new state.
    m_palette = paletteNow;
    m_gradients = gradientsNow;
    m_components = componentsNow;
    m_currentIcons = iconsNow;
    if (current() != shownBefore) {
        // Another theme's picture isn't kept for views that no longer show it.
        ThemePicture::keepOnly(current());
        emit currentChanged();
    }
    if (paletteMoved)
        emit paletteChanged();
    if (gradientsMoved)
        emit gradientsChanged();
    if (componentsMoved)
        emit componentsChanged();
    if (iconsMoved)
        emit iconsChanged();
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
    const QString savedBefore = m_saved;
    const QString densityBefore = density();
    const QString choiceBefore = densityChoice();
    m_choiceFile = path;
    if (path.isEmpty()) {
        m_saved = QStringLiteral("dark");
        m_density.clear();
    } else if (!choiceFileUsable(path)) {
        m_saved = QStringLiteral("dark");
        m_density.clear();
    } else {
        const QSettings settings(path, QSettings::IniFormat);
        m_saved = settings.value(kChoiceKey, QStringLiteral("dark")).toString();
        m_density = settings.value(kDensityKey).toString();
    }
    settle(shownBefore);
    if (m_saved != savedBefore)
        emit savedChanged();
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
    if (!m_preview.isEmpty() && hasTheme(m_preview))
        return m_preview;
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
    const QString savedBefore = m_saved;
    m_preview.clear();
    m_saved = id;
    if (!m_choiceFile.isEmpty() && choiceFileUsable(m_choiceFile)) {
        QSettings settings(m_choiceFile, QSettings::IniFormat);
        settings.setValue(kChoiceKey, id);
        settings.sync();
        // Still switched for this run; it just won't survive a restart.
        if (settings.status() != QSettings::NoError)
            qCWarning(lcTheme, "couldn't save the theme choice to %s", qPrintable(m_choiceFile));
    }
    settle(shownBefore);
    if (m_saved != savedBefore)
        emit savedChanged();
    return true;
}

bool Logos::ThemeStore::preview(const QString& id)
{
    if (!hasTheme(id))
        return false;
    const QString shownBefore = current();
    m_preview = id;
    settle(shownBefore);
    return true;
}

void Logos::ThemeStore::endPreview()
{
    const QString shownBefore = current();
    m_preview.clear();
    settle(shownBefore);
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
    if (!m_choiceFile.isEmpty() && choiceFileUsable(m_choiceFile)) {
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
    QHash<QString, ThemePicture::Info> pictures;
    QHash<QString, QByteArray> published;
    QHash<QString, QVariantMap> icons;
    for (const QString& root : std::as_const(m_dirs)) {
        const QDir dir(root);
        if (!dir.exists())
            continue;
        auto entries = dir.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
        if (root == kBuiltinDir) {
            const auto place = [](const QFileInfo& f) {
                const qsizetype i = kBuiltinOrder.indexOf(f.fileName());
                return i < 0 ? kBuiltinOrder.size() : i;
            };
            std::stable_sort(entries.begin(), entries.end(), [&](const QFileInfo& a, const QFileInfo& b) {
                return place(a) < place(b);
            });
        }
        for (const QFileInfo& sub : std::as_const(entries)) {
            const QFileInfo doc(sub.absoluteFilePath() + QStringLiteral("/theme.json"));
            // No links: a theme may only read the file inside its own folder.
            if (Logos::ThemeFiles::isLink(sub) || Logos::ThemeFiles::isLink(doc) || !doc.isFile())
                continue;
            Logos::ThemeFiles::Problem problem;
            const QByteArray data = Logos::ThemeFiles::read(doc.absoluteFilePath(),
                                                            maxDocumentBytes, false, &problem);
            if (problem != Logos::ThemeFiles::Problem::None) {
                qCWarning(lcTheme, "skipping %s: %s", qPrintable(doc.absoluteFilePath()),
                          qPrintable(Logos::ThemeFiles::describe(problem)));
                continue;
            }
            const QVariantMap result = parseDocument(data);
            if (!result.value("ok").toBool()) {
                qCWarning(lcTheme, "rejected %s: %s", qPrintable(doc.absoluteFilePath()),
                         qPrintable(result.value("errors").toStringList().join(QStringLiteral("; "))));
                continue;
            }
            QVariantMap theme = result.value("theme").toMap();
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
            // Its picture is checked as a file here and read only when shown.
            // Apps see whether there is one, nothing more.
            const QVariantMap picture = theme.take("pictures").toMap().value("background").toMap();
            if (!picture.isEmpty()) {
                const QFileInfo file(sub.absoluteFilePath() + QLatin1Char('/') + ThemePicture::fileName);
                QString why = Logos::ThemeFiles::isLink(file) ? QStringLiteral("a link")
                    : !file.exists()  ? QStringLiteral("missing")
                    : !file.isFile()  ? QStringLiteral("not a regular file")
                    : file.size() > ThemePicture::maxFileBytes ? QStringLiteral("larger than 8 MiB")
                                                               : QString();
                QByteArray content = picture.value("sha256").toString().toLatin1();
                // By hand, without one: its bytes as read now, so another
                // picture gets another URL even at the same size and time,
                // and isn't shown until themes are read again.
                if (why.isEmpty() && content.isEmpty()) {
                    Logos::ThemeFiles::Problem problem;
                    const QByteArray bytes = Logos::ThemeFiles::read(file.absoluteFilePath(),
                                                                     ThemePicture::maxFileBytes, false, &problem);
                    if (problem != Logos::ThemeFiles::Problem::None)
                        why = Logos::ThemeFiles::describe(problem);
                    content = QCryptographicHash::hash(bytes, QCryptographicHash::Sha256).toHex();
                }
                if (why.isEmpty()) {
                    ThemePicture::Info info;
                    info.path = file.absoluteFilePath();
                    info.sha256 = content;
                    info.tint = picture.value("tint").value<QColor>();
                    info.strength = picture.value("tintStrength").toDouble();
                    info.theme = { { "palette", theme.value("palette") },
                                   { "gradients", theme.value("gradients") },
                                   { "components", theme.value("components") } };
                    // What changes the picture as shown changes its URL, so
                    // no image cache keeps the old one.
                    const QColor under = info.tint.isValid()
                        ? info.tint : pictureTint(theme.value("palette").toMap());
                    QCryptographicHash key(QCryptographicHash::Sha256);
                    key.addData(content);
                    key.addData(under.name().toLatin1());
                    key.addData(QByteArray::number(info.strength));
                    for (const PictureLabel& l : pictureLabels(info.theme, under))
                        key.addData(l.text.name(QColor::HexArgb).toLatin1() + l.layer.name(QColor::HexArgb).toLatin1()
                                    + QByteArray::number(l.ratio));
                    info.key = QString::fromLatin1(key.result().toHex().left(16));
                    pictures.insert(id, info);
                } else {
                    qCWarning(lcTheme, "picture of %s skipped: %s", qPrintable(id), qPrintable(why));
                }
            }
            theme.insert("hasPicture", pictures.contains(id));
            // Apps get each icon's URL, not its SVG.
            const QVariantMap svgs = theme.take("icons").toMap();
            QVariantMap urls;
            for (auto it = svgs.cbegin(); it != svgs.cend(); ++it) {
                const QByteArray svg = it.value().toByteArray();
                const QString key = ThemeIcons::keyOf(svg);
                published.insert(key, svg);
                urls.insert(it.key(), QUrl(QStringLiteral("image://%1/%2")
                                               .arg(QLatin1String(ThemeIcons::providerName), key)));
            }
            if (!urls.isEmpty())
                icons.insert(id, urls);
            sources.insert(id, root);
            theme.insert("builtin", root == kBuiltinDir);
            found << theme;
        }
    }

    ThemePicture::publish(pictures);
    ThemeIcons::publish(published);
    m_icons = icons;
    m_themes = found;
    m_sources = sources;
    // A preview ends with its theme, so it doesn't come back with it.
    if (!hasTheme(m_preview))
        m_preview.clear();
    emit themesChanged();
    settle(shownBefore);
}

QColor Logos::ThemeStore::pictureTint(const QVariantMap& palette)
{
    QColor c = palette.contains("background") ? palette.value("background").value<QColor>()
                                              : darkPalette().value("background").value<QColor>();
    c.setAlpha(255);
    return c;
}

double Logos::ThemeStore::pictureTintStrength(const QImage& image, const QVariantMap& theme,
                                              const QColor& tint, double strength)
{
    if (image.isNull())
        return strength;
    const QVariantMap palette = theme.value("palette").toMap();
    // luminance() of an 8-bit channel, looked up.
    static const auto linear = [] {
        std::array<double, 256> t{};
        for (int v = 0; v < 256; ++v)
            t[v] = v / 255.0 <= 0.03928 ? v / 255.0 / 12.92 : std::pow((v / 255.0 + 0.055) / 1.055, 2.4);
        return t;
    }();
    const auto lum = [](int r, int g, int b) {
        return 0.2126 * linear[r] + 0.7152 * linear[g] + 0.0722 * linear[b];
    };
    // At least `ratio` between every luminance in [lo1, hi1] and every one
    // in [lo2, hi2]: one range all darker than the other, or all lighter.
    const auto apart = [](double lo1, double hi1, double lo2, double hi2, double ratio) {
        return (lo2 + 0.05) / (hi1 + 0.05) >= ratio || (lo1 + 0.05) / (hi2 + 0.05) >= ratio;
    };

    const QColor under = tint.isValid() ? tint : pictureTint(palette);
    struct Target { int rgb[3]; int alpha; double luminance; int layer[3]; int layerAlpha; double ratio; };
    QList<Target> targets;
    for (const PictureLabel& l : pictureLabels(theme, under))
        targets.append({ { l.text.red(), l.text.green(), l.text.blue() }, l.text.alpha(), luminance(l.text),
                         { l.layer.red(), l.layer.green(), l.layer.blue() }, l.layer.alpha(), l.ratio });

    // The darkest and lightest of each part, channel by channel: an average
    // would hide a fine pattern's light half. With the pixels right of and
    // below it, as smooth scaling mixes each 2 × 2 block: every block is
    // then within the part of its top left pixel.
    const QImage rgb = image.convertToFormat(QImage::Format_RGB32);
    const int width = rgb.width(), height = rgb.height();
    const int cols = std::min(64, width), rows = std::min(64, height);
    const auto partOf = [](int i, int parts, int size) { return int(qint64(std::max(i, 0)) * parts / size); };
    std::vector<int> firstCol(width), lastCol(width);
    for (int x = 0; x < width; ++x) {
        firstCol[x] = partOf(x - 1, cols, width);
        lastCol[x] = partOf(x, cols, width);
    }
    std::vector<std::array<int, 6>> cells(size_t(cols) * rows, { 255, 255, 255, 0, 0, 0 });
    std::vector<std::array<int, 6>> line(cols);
    for (int y = 0; y < height; ++y) {
        line.assign(cols, { 255, 255, 255, 0, 0, 0 });
        const auto* px = reinterpret_cast<const QRgb*>(rgb.constScanLine(y));
        for (int x = 0; x < width; ++x) {
            const int v[3] = { qRed(px[x]), qGreen(px[x]), qBlue(px[x]) };
            for (int col = firstCol[x]; col <= lastCol[x]; ++col) {
                auto& c = line[col];
                for (int k = 0; k < 3; ++k) {
                    c[k] = std::min(c[k], v[k]);
                    c[k + 3] = std::max(c[k + 3], v[k]);
                }
            }
        }
        for (int row = partOf(y - 1, rows, height); row <= partOf(y, rows, height); ++row)
            for (int col = 0; col < cols; ++col) {
                auto& c = cells[size_t(row) * cols + col];
                for (int k = 0; k < 3; ++k) {
                    c[k] = std::min(c[k], line[col][k]);
                    c[k + 3] = std::max(c[k + 3], line[col][k + 3]);
                }
            }
    }

    // Whether every target reads on part `c` under the tint at alpha `a`.
    const int tintRgb[3] = { under.red(), under.green(), under.blue() };
    const auto partReads = [&](const std::array<int, 6>& c, int a) {
        // The part as shown: each channel only rises with the picture's.
        int shownLow[3], shownHigh[3];
        for (int k = 0; k < 3; ++k) {
            shownLow[k] = ThemePicture::mixed(c[k], tintRgb[k], a);
            shownHigh[k] = ThemePicture::mixed(c[k + 3], tintRgb[k], a);
        }
        const double shownLo = lum(shownLow[0], shownLow[1], shownLow[2]);
        const double shownHi = lum(shownHigh[0], shownHigh[1], shownHigh[2]);
        for (const Target& t : std::as_const(targets)) {
            // Under a see-through layer: its mixes over the darkest and
            // the lightest, rounded outwards.
            int low[3], high[3];
            double lo = shownLo, hi = shownHi;
            if (t.layerAlpha > 0) {
                for (int k = 0; k < 3; ++k) {
                    low[k] = (t.layer[k] * t.layerAlpha + shownLow[k] * (255 - t.layerAlpha)) / 255;
                    high[k] = (t.layer[k] * t.layerAlpha + shownHigh[k] * (255 - t.layerAlpha) + 254) / 255;
                }
                lo = lum(low[0], low[1], low[2]);
                hi = lum(high[0], high[1], high[2]);
            } else {
                std::copy(shownLow, shownLow + 3, low);
                std::copy(shownHigh, shownHigh + 3, high);
            }
            if (t.alpha == 255) {
                if (!apart(t.luminance, t.luminance, lo, hi, t.ratio))
                    return false;
                continue;
            }
            // Text with alpha over the part: between its mixes over the
            // darkest and the lightest, rounded outwards.
            int textLow[3], textHigh[3];
            for (int k = 0; k < 3; ++k) {
                textLow[k] = (t.rgb[k] * t.alpha + low[k] * (255 - t.alpha)) / 255;
                textHigh[k] = (t.rgb[k] * t.alpha + high[k] * (255 - t.alpha) + 254) / 255;
            }
            if (!apart(lum(textLow[0], textLow[1], textLow[2]), lum(textHigh[0], textHigh[1], textHigh[2]),
                       lo, hi, t.ratio))
                return false;
        }
        return true;
    };
    // The part that failed last is tried first: it usually fails again.
    size_t lastFailed = 0;
    const auto reads = [&](double s) {
        const int a = ThemePicture::alphaOf(s);
        if (!partReads(cells[lastFailed], a))
            return false;
        for (size_t i = 0; i < cells.size(); ++i)
            if (!partReads(cells[i], a)) {
                lastFailed = i;
                return false;
            }
        return true;
    };
    if (reads(strength))
        return strength;
    for (int step = int(std::floor(strength * 100)) + 1; step < 100; ++step)
        if (reads(step / 100.0))
            return step / 100.0;
    return 1;
}

QStringList Logos::ThemeStore::withFirst(QStringList messages, const QString& message)
{
    // A capped list ends "and N more".
    static const QRegularExpression more(QStringLiteral("^and (\\d+) more$"));
    messages.prepend(message);
    if (messages.size() <= kMaxMessages)
        return messages;
    const auto m = more.match(messages.last());
    const qsizetype hidden = (m.hasMatch() ? m.captured(1).toLongLong() : 1) + 1;
    messages.removeAt(kMaxMessages - 1);
    messages.last() = QStringLiteral("and %1 more").arg(hidden);
    return messages;
}

QVariantMap Logos::ThemeStore::parseDocument(const QByteArray& data, Validation validation)
{
    QStringList errors, warnings;
    auto result = [&](const QVariantMap& theme = {}) {
        return QVariantMap{
            { "ok", errors.isEmpty() }, { "errors", capped(errors) },
            { "warnings", capped(warnings) },
            { "theme", errors.isEmpty() ? theme : QVariantMap{} },
        };
    };

    const bool strict = validation == Validation::Strict;
    // A shared file may carry a picture; an installed one is without it.
    if (data.size() > (strict ? ThemePicture::maxSharedBytes : maxDocumentBytes)) {
        errors << (strict ? QStringLiteral("document is larger than 6 MiB")
                          : QStringLiteral("document is larger than 64 KiB"));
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
    QVariantMap theme = readIdentity(doc, strict, errors, warnings);
    warnUnknownKeys(doc, warnings);
    QVariantMap palette = readPalette(doc, strict, errors, warnings);
    const QVariantMap gradients = readGradients(doc, strict, errors, warnings);
    const QVariantMap components = readComponents(doc, strict, errors, warnings);
    QVariantMap pictures = readPictures(doc, strict, errors, warnings);
    const QVariantMap icons = readIcons(doc, strict, errors, warnings);
    // Dark's white would be unreadable on a light primary, or a light end of
    // its gradient.
    if (!palette.contains("primaryForeground")) {
        if (gradients.contains("primary"))
            palette.insert("primaryForeground", labelOn(
                surfacesOf(QStringLiteral("primary"), gradients.value("primary").toMap(), palette)));
        else if (palette.contains("primary"))
            palette.insert("primaryForeground", readableOn({ palette.value("primary").value<QColor>() }));
    }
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
    // Text that can't be seen fails an install; an installed file loads with a
    // warning, as a bad colour does.
    QStringList& low = strict ? errors : warnings;
    checkGradientContrast(gradients, palette, low, warnings);
    checkPaletteContrast(palette, gradients, low);
    QVariantMap full = darkPalette();
    for (auto it = palette.cbegin(); it != palette.cend(); ++it)
        full.insert(it.key(), it.value());
    checkComponents(components, full, gradients, low, warnings);
    // Install raises the tint until the text reads on the picture; on the
    // tint itself, it must show.
    QVariantMap background = pictures.value("background").toMap();
    const QColor tint = background.value("tint").value<QColor>();
    bool unseen = false;
    if (tint.isValid()) {
        const QVariantMap shown{ { "palette", palette }, { "gradients", gradients }, { "components", components } };
        for (const PictureLabel& l : pictureLabels(shown, tint)) {
            const double ratio = readability(l.text, over(l.layer, tint));
            if (ratio >= kUnseen)
                continue;
            unseen = true;
            low << (l.on.isEmpty()
                ? QStringLiteral("%1 can't be seen on 'pictures.background.tint' (%2:1)").arg(l.name, ratioText(ratio))
                : QStringLiteral("%1 can't be seen on %2 over 'pictures.background.tint' (%3:1)")
                      .arg(l.name, l.on, ratioText(ratio)));
        }
    }
    // Loaded anyway, the page's colour is laid over the picture instead.
    if (unseen && !strict) {
        background.remove("tint");
        pictures.insert("background", background);
    }
    theme.insert("palette", palette);
    theme.insert("gradients", gradients);
    theme.insert("components", components);
    theme.insert("pictures", pictures);
    theme.insert("icons", icons);
    return result(theme);
}
