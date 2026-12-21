#include "ThemeIcons.h"

#include <QCryptographicHash>
#include <QMap>
#include <QMutex>
#include <QPainter>
#include <QRegularExpression>
#include <QSet>
#include <QSvgRenderer>
#include <QtMath>
#include <QTransform>
#include <QXmlStreamReader>
#include <QXmlStreamWriter>

#include <algorithm>
#include <cmath>
#include <optional>

namespace {

using namespace Logos::ThemeIcons;

struct Icon
{
    const char* name;
    QRgb colour;
    double width;
    double height;
};
// Each default's colour and size; tst_ThemeIcons holds them to the files.
constexpr Icon kIcons[] = {
    { "back", 0xFF5C5C5C, 20, 20 },
    { "arrowLeft", 0xFF5C5C5C, 20, 20 },
    { "arrowLeftDouble", 0xFF5C5C5C, 20, 20 },
    { "arrowRight", 0xFF5C5C5C, 20, 20 },
    { "arrowRightDouble", 0xFF5C5C5C, 20, 20 },
    { "triangleUp", 0xFF969696, 20, 10 },
    { "triangleDown", 0xFF969696, 20, 10 },
    { "refresh", 0xFF969696, 20, 20 },
    { "install", 0xFF969696, 20, 20 },
    { "trash", 0xFF969696, 20, 20 },
    { "more", 0xFF969696, 20, 20 },
    { "search", 0xFFA4A4A4, 20, 20 },
    { "filter", 0xFF969696, 16, 16 },
    { "close", 0xFFFFFFFF, 37, 37 },
    { "copy", 0xFFFFFFFF, 24, 24 },
    { "check", 0xFFFFFFFF, 24, 24 },
    { "grid", 0xFFFFFFFF, 20, 20 },
    { "list", 0xFF727272, 20, 20 },
    { "pages", 0xFFED7B58, 14, 15 },
    { "warning", 0xFF0D1625, 24, 24 },
    { "info", 0xFF0D1625, 24, 24 },
    { "dashboard", 0xFF969696, 24, 24 },
    { "modules", 0xFF969696, 24, 24 },
    { "settings", 0xFF969696, 24, 24 },
    { "workspace", 0xFF141414, 58, 50 },
};

const Icon* iconNamed(const QString& name)
{
    for (const Icon& icon : kIcons)
        if (name == QLatin1String(icon.name))
            return &icon;
    return nullptr;
}

const QString kSvgNs = QStringLiteral("http://www.w3.org/2000/svg");
constexpr double kMaxMatrixScale = 1000;
// How far past its viewBox a shape may reach, in viewBox sides: further
// out it only costs time to draw.
constexpr double kReach = 2;

bool isDigit(QChar c) { return c >= u'0' && c <= u'9'; }
bool isSpace(QChar c) { return c == u' ' || c == u'\t' || c == u'\n' || c == u'\r' || c == u'\f'; }

void skipSpaces(QStringView s, qsizetype& i)
{
    while (i < s.size() && isSpace(s[i]))
        ++i;
}
// Spaces, then at most one comma, then spaces.
void skipSeparator(QStringView s, qsizetype& i)
{
    skipSpaces(s, i);
    if (i < s.size() && s[i] == u',') {
        ++i;
        skipSpaces(s, i);
    }
}

QString number(double v)
{
    return QString::number(v, 'g', QLocale::FloatingPointShortest);
}

// An SVG number at `i`, moving past it: finite and within ±maxCoordinate.
bool readNumber(QStringView s, qsizetype& i, double* out)
{
    qsizetype j = i;
    if (j < s.size() && (s[j] == u'+' || s[j] == u'-'))
        ++j;
    int digits = 0;
    while (j < s.size() && isDigit(s[j])) {
        ++j;
        ++digits;
    }
    if (j < s.size() && s[j] == u'.') {
        ++j;
        while (j < s.size() && isDigit(s[j])) {
            ++j;
            ++digits;
        }
    }
    if (digits == 0)
        return false;
    if (j < s.size() && (s[j] == u'e' || s[j] == u'E')) {
        qsizetype k = j + 1;
        if (k < s.size() && (s[k] == u'+' || s[k] == u'-'))
            ++k;
        if (k < s.size() && isDigit(s[k])) {
            while (k < s.size() && isDigit(s[k]))
                ++k;
            j = k;
        }
    }
    bool ok = false;
    const double v = s.sliced(i, j - i).toString().toDouble(&ok);
    if (!ok || !std::isfinite(v) || std::abs(v) > maxCoordinate)
        return false;
    *out = v;
    i = j;
    return true;
}

// The whole of `s` as one number, with "px" allowed after it.
std::optional<double> lengthOf(const QString& s)
{
    QStringView v = QStringView(s).trimmed();
    if (v.endsWith(u"px", Qt::CaseInsensitive))
        v.chop(2);
    qsizetype i = 0;
    double out = 0;
    if (!readNumber(v, i, &out) || i != v.size())
        return std::nullopt;
    return out;
}

// A number, or a percentage of 1, from 0 to 1.
std::optional<double> fractionOf(QStringView v)
{
    v = v.trimmed();
    const bool percent = v.endsWith(u'%');
    if (percent)
        v.chop(1);
    qsizetype i = 0;
    double out = 0;
    if (!readNumber(v, i, &out) || i != v.size())
        return std::nullopt;
    return std::clamp(percent ? out / 100 : out, 0.0, 1.0);
}

// A number, with or without a % after it.
bool isComponent(QStringView v)
{
    if (v.endsWith(u'%'))
        v.chop(1);
    qsizetype i = 0;
    double n = 0;
    return readNumber(v, i, &n) && i == v.size();
}

// Where a shape reaches: a box around every point it draws through.
struct Extent
{
    double left = 0, top = 0, right = 0, bottom = 0;
    bool any = false;
    void add(QPointF p)
    {
        if (!any) {
            left = right = p.x();
            top = bottom = p.y();
            any = true;
            return;
        }
        left = std::min(left, p.x());
        right = std::max(right, p.x());
        top = std::min(top, p.y());
        bottom = std::max(bottom, p.y());
    }
};

// Points along the arc SVG draws from `from` to `to` (SVG 1.1, F.6.5):
// enough to tell how far it reaches.
void addArc(QPointF from, QPointF to, double rx, double ry, double degrees, bool large, bool sweep,
            Extent* extent)
{
    rx = std::abs(rx);
    ry = std::abs(ry);
    if (rx == 0 || ry == 0 || from == to)
        return;
    const double phi = qDegreesToRadians(degrees);
    const double c = std::cos(phi), s = std::sin(phi);
    const double hx = (from.x() - to.x()) / 2, hy = (from.y() - to.y()) / 2;
    const double x1 = c * hx + s * hy, y1 = -s * hx + c * hy;
    const double lambda = x1 * x1 / (rx * rx) + y1 * y1 / (ry * ry);
    if (lambda > 1) {
        rx *= std::sqrt(lambda);
        ry *= std::sqrt(lambda);
    }
    const double den = rx * rx * y1 * y1 + ry * ry * x1 * x1;
    double k = std::sqrt(std::max(0.0, (rx * rx * ry * ry - den) / den));
    if (large == sweep)
        k = -k;
    const double cx1 = k * rx * y1 / ry, cy1 = -k * ry * x1 / rx;
    const double cx = c * cx1 - s * cy1 + (from.x() + to.x()) / 2;
    const double cy = s * cx1 + c * cy1 + (from.y() + to.y()) / 2;
    const double start = std::atan2((y1 - cy1) / ry, (x1 - cx1) / rx);
    double angle = std::atan2((-y1 - cy1) / ry, (-x1 - cx1) / rx) - start;
    if (sweep && angle < 0)
        angle += 2 * M_PI;
    else if (!sweep && angle > 0)
        angle -= 2 * M_PI;
    constexpr int kSteps = 16;
    for (int i = 1; i < kSteps; ++i) {
        const double t = start + angle * i / kSteps;
        extent->add({ cx + rx * std::cos(t) * c - ry * std::sin(t) * s,
                      cy + rx * std::cos(t) * s + ry * std::sin(t) * c });
    }
}

// "M x y L x y …": a command letter for each segment, the numbers written
// again. A repeated moveto is written as the lineto it draws.
std::optional<QString> pathData(QStringView d, int* segments, Extent* extent)
{
    static const QString commands = QStringLiteral("MmLlHhVvCcSsQqTtAaZz");
    const auto arity = [](QChar c) {
        switch (c.toUpper().unicode()) {
        case 'M': case 'L': case 'T': return 2;
        case 'H': case 'V': return 1;
        case 'C': return 6;
        case 'S': case 'Q': return 4;
        case 'A': return 7;
        default: return 0;
        }
    };
    QString out;
    QChar command;
    QChar previous;
    QPointF at, start, cubic, quad;
    qsizetype i = 0;
    skipSpaces(d, i);
    while (i < d.size()) {
        bool repeated = false;
        if (commands.contains(d[i])) {
            command = d[i++];
            if (out.isEmpty() && command.toUpper() != u'M')
                return std::nullopt;
        } else if (command.isNull() || command.toUpper() == u'Z') {
            return std::nullopt;
        } else {
            repeated = true;
        }
        if (++*segments > maxSegments)
            return std::nullopt;
        const QChar up = command.toUpper();
        const int count = arity(command);
        double a[7] = {};
        skipSpaces(d, i);
        for (int k = 0; k < count; ++k) {
            if (up == u'A' && (k == 3 || k == 4)) {
                if (i >= d.size() || (d[i] != u'0' && d[i] != u'1'))
                    return std::nullopt;
                a[k] = d[i++] == u'1' ? 1 : 0;
            } else if (!readNumber(d, i, &a[k])) {
                return std::nullopt;
            }
            skipSeparator(d, i);
        }
        skipSpaces(d, i);

        const bool relative = command.isLower();
        const QPointF o = relative ? at : QPointF();
        QChar written = command;
        int first = 0;
        int writtenCount = count;
        switch (up.unicode()) {
        case 'M':
            at = o + QPointF(a[0], a[1]);
            if (repeated)
                written = relative ? u'l' : u'L';
            else
                start = at;
            break;
        case 'L':
            at = o + QPointF(a[0], a[1]);
            break;
        case 'H':
            at.setX((relative ? at.x() : 0) + a[0]);
            break;
        case 'V':
            at.setY((relative ? at.y() : 0) + a[0]);
            break;
        case 'C':
            extent->add(o + QPointF(a[0], a[1]));
            cubic = o + QPointF(a[2], a[3]);
            extent->add(cubic);
            at = o + QPointF(a[4], a[5]);
            break;
        case 'S':
            extent->add(previous == u'C' || previous == u'S' ? 2 * at - cubic : at);
            cubic = o + QPointF(a[0], a[1]);
            extent->add(cubic);
            at = o + QPointF(a[2], a[3]);
            break;
        case 'Q':
            quad = o + QPointF(a[0], a[1]);
            extent->add(quad);
            at = o + QPointF(a[2], a[3]);
            break;
        case 'T':
            quad = previous == u'Q' || previous == u'T' ? 2 * at - quad : at;
            extent->add(quad);
            at = o + QPointF(a[0], a[1]);
            break;
        case 'A': {
            const QPointF to = o + QPointF(a[5], a[6]);
            // An arc with no radius is a line, as SVG draws it.
            if (a[0] == 0 || a[1] == 0) {
                written = relative ? u'l' : u'L';
                first = 5;
                writtenCount = 2;
            } else {
                addArc(at, to, a[0], a[1], a[2], a[3] != 0, a[4] != 0, extent);
            }
            at = to;
            break;
        }
        case 'Z':
            at = start;
            break;
        }
        extent->add(at);
        previous = up;

        if (!out.isEmpty())
            out += u' ';
        out += written;
        for (int k = first; k < first + writtenCount; ++k)
            out += u' ' + number(a[k]);
    }
    return out;
}

// "x y x y …", at least one point.
std::optional<QString> pointsOf(QStringView s, int* segments, Extent* extent)
{
    QList<double> numbers;
    qsizetype i = 0;
    skipSpaces(s, i);
    while (i < s.size()) {
        double v = 0;
        if (!readNumber(s, i, &v))
            return std::nullopt;
        numbers << v;
        skipSeparator(s, i);
    }
    if (numbers.isEmpty() || numbers.size() % 2)
        return std::nullopt;
    *segments += int(numbers.size() / 2);
    if (*segments > maxSegments)
        return std::nullopt;
    QStringList out;
    for (qsizetype k = 0; k < numbers.size(); k += 2) {
        extent->add({ numbers[k], numbers[k + 1] });
        out << number(numbers[k]) << number(numbers[k + 1]);
    }
    return out.join(u' ');
}

bool withinScale(const QTransform& t)
{
    for (const double v : { t.m11(), t.m12(), t.m21(), t.m22() })
        if (!std::isfinite(v) || std::abs(v) > kMaxMatrixScale)
            return false;
    for (const double v : { t.dx(), t.dy() })
        if (!std::isfinite(v) || std::abs(v) > maxCoordinate)
            return false;
    return true;
}

QString matrixOf(const QTransform& t)
{
    return QStringLiteral("matrix(%1 %2 %3 %4 %5 %6)")
        .arg(number(t.m11()), number(t.m12()), number(t.m21()), number(t.m22()), number(t.dx()), number(t.dy()));
}

// One matrix for the whole list, within bounds.
std::optional<QTransform> transformOf(QStringView s)
{
    QTransform total;
    qsizetype i = 0;
    skipSeparator(s, i);
    while (i < s.size()) {
        const qsizetype nameStart = i;
        while (i < s.size() && s[i].isLetter() && s[i].unicode() < 0x80)
            ++i;
        const QString name = s.sliced(nameStart, i - nameStart).toString();
        skipSpaces(s, i);
        if (i >= s.size() || s[i] != u'(')
            return std::nullopt;
        ++i;
        skipSpaces(s, i);
        QList<double> a;
        while (i < s.size() && s[i] != u')') {
            double v = 0;
            if (a.size() == 6 || !readNumber(s, i, &v))
                return std::nullopt;
            a << v;
            skipSeparator(s, i);
        }
        if (i >= s.size())
            return std::nullopt;
        ++i;
        const qsizetype n = a.size();
        QTransform t;
        if (name == u"matrix" && n == 6) {
            t = QTransform(a[0], a[1], a[2], a[3], a[4], a[5]);
        } else if (name == u"translate" && (n == 1 || n == 2)) {
            t.translate(a[0], n == 2 ? a[1] : 0);
        } else if (name == u"scale" && (n == 1 || n == 2)) {
            t.scale(a[0], n == 2 ? a[1] : a[0]);
        } else if (name == u"rotate" && (n == 1 || n == 3)) {
            if (n == 3)
                t.translate(a[1], a[2]);
            t.rotate(a[0]);
            if (n == 3)
                t.translate(-a[1], -a[2]);
        } else if (name == u"skewX" && n == 1) {
            t = QTransform(1, 0, std::tan(qDegreesToRadians(a[0])), 1, 0, 0);
        } else if (name == u"skewY" && n == 1) {
            t = QTransform(1, std::tan(qDegreesToRadians(a[0])), 0, 1, 0, 0);
        } else {
            return std::nullopt;
        }
        // The list applies right to left: "a b" is a(b(point)).
        total = t * total;
        skipSeparator(s, i);
    }
    if (!withinScale(total))
        return std::nullopt;
    return total;
}

enum class Paint { None, Colour, Inherit, Refused };
struct PaintValue
{
    Paint kind;
    double alpha = 1;
};
PaintValue paintOf(const QString& value)
{
    static const QRegularExpression function(QStringLiteral("^(?:rgb|rgba|hsl|hsla)\\(([0-9.,%\\s+-]*)\\)$"),
                                             QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression separators(QStringLiteral("[\\s,]+"));
    const QString v = value.trimmed();
    const QString word = v.toLower();
    if (word == u"none" || word == u"transparent")
        return { Paint::None };
    if (word == u"inherit")
        return { Paint::Inherit };
    if (word == u"currentcolor")
        return { Paint::Colour };
    if (v.startsWith(u'#')) {
        // CSS's #rgb, #rgba, #rrggbb and #rrggbbaa.
        const QString hex = v.mid(1);
        for (const QChar c : hex)
            if (!isDigit(c) && !(c.toLower() >= u'a' && c.toLower() <= u'f'))
                return { Paint::Refused };
        if (hex.size() == 3 || hex.size() == 6)
            return { Paint::Colour };
        if (hex.size() == 4)
            return { Paint::Colour, hex.right(1).toInt(nullptr, 16) / 15.0 };
        if (hex.size() == 8)
            return { Paint::Colour, hex.right(2).toInt(nullptr, 16) / 255.0 };
        return { Paint::Refused };
    }
    if (const QRegularExpressionMatch m = function.match(v); m.hasMatch()) {
        const QStringList args = m.captured(1).split(separators, Qt::SkipEmptyParts);
        if (args.size() < 3 || !std::all_of(args.cbegin(), args.cbegin() + 3, [](const QString& a) { return isComponent(a); }))
            return { Paint::Refused };
        if (args.size() == 3)
            return { Paint::Colour };
        if (const std::optional<double> alpha = args.size() == 4 ? fractionOf(args[3]) : std::nullopt)
            return { Paint::Colour, *alpha };
        return { Paint::Refused };
    }
    if (QColor::isValidColorName(v))
        return { Paint::Colour };
    return { Paint::Refused };
}

// A name as a message shows it: [A-Za-z0-9_-], at most 32.
QString shown(const QString& name)
{
    QString out;
    for (const QChar c : name.left(32))
        out += c.unicode() < 0x80 && (c.isLetterOrNumber() || c == u'_' || c == u'-') ? c : QChar(u'?');
    return out;
}

const QStringList& presentation()
{
    static const QStringList keys = {
        "fill", "stroke", "stroke-width", "stroke-linecap", "stroke-linejoin", "stroke-miterlimit",
        "fill-rule", "opacity", "fill-opacity", "stroke-opacity",
    };
    return keys;
}
// Left out, but they change how an icon draws, so the author is told.
const QStringList& unsupported()
{
    static const QStringList keys = {
        "clip-path", "mask", "filter", "marker", "marker-start", "marker-mid", "marker-end",
        "stroke-dasharray", "paint-order", "vector-effect",
    };
    return keys;
}

struct Node
{
    QString name;
    QList<std::pair<QString, QString>> attributes;
    QList<Node> children;
};

// What an element gets from its groups.
struct Inherited
{
    // To the root's user space, the viewBox's.
    QTransform ctm;
    // A paint's own alpha and the opacity set for it, and what was written:
    // the colour written has no alpha, so the two are written as one.
    double fillAlpha = 1, fillOpacity = 1, fillWritten = 1;
    double strokeAlpha = 1, strokeOpacity = 1, strokeWritten = 1;
};

class Reader
{
public:
    Reader(const QColor& colour, const QSizeF& size, QStringList* ignored)
        : m_colour(colour), m_size(size), m_ignored(ignored)
    {
    }

    QByteArray run(const QString& svg, QString* problem);

private:
    enum class Read { Ok, Skip, Refused };
    Read element(QXmlStreamReader& xml, int depth, bool unused, const Inherited& parent, Node* node);
    Read declarations(const QString& element, const QXmlStreamAttributes& attrs,
                      QMap<QString, QString>* props);
    bool presentationOut(const QString& key, const QString& value, Inherited* own, Node* node);
    Read geometry(const QString& name, const QMap<QString, QString>& props, const QTransform& ctm, Node* node);
    bool near(const Extent& extent, const QTransform& ctm) const;
    Read refuse(const QString& why)
    {
        if (m_problem.isEmpty())
            m_problem = why;
        return Read::Refused;
    }

    QColor m_colour;
    QSizeF m_size;
    QStringList* m_ignored;
    QString m_problem;
    int m_elements = 0;
    int m_segments = 0;
    QRectF m_viewBox;
};

Reader::Read Reader::declarations(const QString& element, const QXmlStreamAttributes& attrs,
                                  QMap<QString, QString>* props)
{
    for (const QXmlStreamAttribute& a : attrs) {
        // xlink:href, xml:space and the like: nothing an allowed shape draws.
        if (!a.namespaceUri().isEmpty())
            continue;
        props->insert(a.name().toString(), a.value().toString());
    }
    // A style's declarations override the attributes, as in CSS.
    const QString style = props->take(QStringLiteral("style"));
    if (style.contains(u'\\') || style.contains(QLatin1String("/*")))
        return refuse(QStringLiteral("<%1> has a 'style' with escapes or comments").arg(element));
    for (const QString& part : style.split(u';', Qt::SkipEmptyParts)) {
        const qsizetype colon = part.indexOf(u':');
        if (colon < 0)
            continue;
        const QString key = part.left(colon).trimmed().toLower();
        if (key == u"transform")
            return refuse(QStringLiteral("<%1> has a 'transform' in 'style'; use the attribute").arg(element));
        QString value = part.mid(colon + 1).trimmed();
        static const QRegularExpression important(QStringLiteral("\\s*!\\s*important$"),
                                                  QRegularExpression::CaseInsensitiveOption);
        value.remove(important);
        if (presentation().contains(key) || unsupported().contains(key) || key == u"display"
            || key == u"visibility")
            props->insert(key, value);
    }
    return Read::Ok;
}

bool Reader::presentationOut(const QString& key, const QString& value, Inherited* own, Node* node)
{
    const QString v = value.trimmed();
    const QString word = v.toLower();
    if (key == u"fill" || key == u"stroke") {
        const PaintValue paint = paintOf(v);
        switch (paint.kind) {
        case Paint::None:
            node->attributes.append({ key, QStringLiteral("none") });
            return true;
        case Paint::Colour:
            node->attributes.append({ key, m_colour.name() });
            (key == u"fill" ? own->fillAlpha : own->strokeAlpha) = paint.alpha;
            return true;
        case Paint::Inherit:
            return true;
        case Paint::Refused:
            refuse(v.contains(QLatin1String("url("), Qt::CaseInsensitive)
                       ? QStringLiteral("<%1> paints with a gradient or pattern ('%2'); icons are one colour")
                             .arg(node->name, key)
                       : QStringLiteral("<%1> has a '%2' that isn't a colour").arg(node->name, key));
            return false;
        }
    }
    if (word == u"inherit")
        return true;
    if (key == u"stroke-linecap" || key == u"stroke-linejoin" || key == u"fill-rule") {
        static const QMap<QString, QStringList> words = {
            { "stroke-linecap", { "butt", "round", "square" } },
            { "stroke-linejoin", { "miter", "round", "bevel" } },
            { "fill-rule", { "nonzero", "evenodd" } },
        };
        if (!words.value(key).contains(word)) {
            refuse(QStringLiteral("<%1> has a '%2' it can't use").arg(node->name, key));
            return false;
        }
        node->attributes.append({ key, word });
        return true;
    }
    if (key == u"opacity" || key == u"fill-opacity" || key == u"stroke-opacity") {
        const std::optional<double> n = fractionOf(v);
        if (!n) {
            refuse(QStringLiteral("<%1> has a '%2' that isn't a number").arg(node->name, key));
            return false;
        }
        if (key == u"fill-opacity")
            own->fillOpacity = *n;
        else if (key == u"stroke-opacity")
            own->strokeOpacity = *n;
        else
            node->attributes.append({ key, number(*n) });
        return true;
    }
    // stroke-width and stroke-miterlimit
    const std::optional<double> n = lengthOf(v);
    const double max = key == u"stroke-width" ? maxViewBoxSide : 100;
    if (!n || *n < 0 || *n > max) {
        refuse(QStringLiteral("<%1> has a '%2' that isn't a number from 0 to %3")
                   .arg(node->name, key, number(max)));
        return false;
    }
    node->attributes.append({ key, number(*n) });
    return true;
}

// Within kReach of the viewBox, as drawn.
bool Reader::near(const Extent& extent, const QTransform& ctm) const
{
    if (!extent.any)
        return true;
    const QRectF r = ctm.mapRect(QRectF(QPointF(extent.left, extent.top), QPointF(extent.right, extent.bottom)));
    const double reach = kReach * std::max(m_viewBox.width(), m_viewBox.height());
    return r.left() >= m_viewBox.left() - reach && r.right() <= m_viewBox.right() + reach
        && r.top() >= m_viewBox.top() - reach && r.bottom() <= m_viewBox.bottom() + reach;
}

Reader::Read Reader::geometry(const QString& name, const QMap<QString, QString>& props, const QTransform& ctm,
                              Node* node)
{
    QHash<QString, double> values;
    const auto lengths = [&](std::initializer_list<const char*> keys, bool nonNegative) {
        for (const char* key : keys) {
            const QString k = QLatin1String(key);
            if (!props.contains(k))
                continue;
            const std::optional<double> v = lengthOf(props.value(k));
            if (!v || (nonNegative && *v < 0)) {
                refuse(QStringLiteral("<%1> has a '%2' that isn't a number").arg(name, k));
                return false;
            }
            values.insert(k, *v);
            node->attributes.append({ k, number(*v) });
        }
        return true;
    };
    const auto at = [&](const char* key) { return values.value(QLatin1String(key)); };
    Extent extent;
    if (name == u"path") {
        const std::optional<QString> d = pathData(props.value(QStringLiteral("d")), &m_segments, &extent);
        if (!d)
            return m_segments > maxSegments
                ? refuse(QStringLiteral("has more than %1 path segments").arg(maxSegments))
                : refuse(QStringLiteral("<path> has a 'd' it can't read"));
        if (d->isEmpty())
            return Read::Skip;
        node->attributes.append({ QStringLiteral("d"), *d });
    } else if (name == u"polyline" || name == u"polygon") {
        const QString text = props.value(QStringLiteral("points"));
        if (text.trimmed().isEmpty())
            return Read::Skip;
        const std::optional<QString> points = pointsOf(text, &m_segments, &extent);
        if (!points)
            return m_segments > maxSegments
                ? refuse(QStringLiteral("has more than %1 path segments").arg(maxSegments))
                : refuse(QStringLiteral("<%1> has 'points' it can't read").arg(name));
        node->attributes.append({ QStringLiteral("points"), *points });
    } else if (name == u"circle" || name == u"ellipse") {
        if (!lengths({ "cx", "cy" }, false) || !lengths({ "r", "rx", "ry" }, true))
            return Read::Refused;
        const double r = std::max({ at("r"), at("rx"), at("ry") });
        extent.add({ at("cx") - r, at("cy") - r });
        extent.add({ at("cx") + r, at("cy") + r });
    } else if (name == u"line") {
        if (!lengths({ "x1", "y1", "x2", "y2" }, false))
            return Read::Refused;
        extent.add({ at("x1"), at("y1") });
        extent.add({ at("x2"), at("y2") });
    } else if (name == u"rect") {
        if (!lengths({ "x", "y" }, false) || !lengths({ "width", "height", "rx", "ry" }, true))
            return Read::Refused;
        extent.add({ at("x"), at("y") });
        extent.add({ at("x") + at("width"), at("y") + at("height") });
    }
    if (!near(extent, ctm))
        return refuse(QStringLiteral("<%1> draws far outside the 'viewBox'").arg(name));
    return Read::Ok;
}

// The element `xml` is on, into `node`; the reader ends on its end.
// `unused`: inside a part that draws nothing (defs, title, …), only counted.
Reader::Read Reader::element(QXmlStreamReader& xml, int depth, bool unused, const Inherited& parent, Node* node)
{
    static const QSet<QString> shapes = { "path", "circle", "ellipse", "line", "polyline", "polygon", "rect" };
    static const QSet<QString> skipped = { "defs", "title", "desc", "metadata" };
    if (++m_elements > maxElements)
        return refuse(QStringLiteral("has more than %1 elements").arg(maxElements));
    if (depth > maxDepth)
        return refuse(QStringLiteral("nests deeper than %1").arg(maxDepth));

    const QString name = xml.name().toString();
    const bool foreign = !xml.namespaceUri().isEmpty() && xml.namespaceUri() != kSvgNs;
    // Its rules would apply by class, which icons don't read.
    if (unused && name == u"style" && m_ignored && !m_ignored->contains(QStringLiteral("<style>")))
        m_ignored->append(QStringLiteral("<style>"));
    bool skip = unused || foreign || skipped.contains(name);
    if (!skip && depth == 1 && name != u"svg")
        return refuse(QStringLiteral("isn't an <svg>"));
    if (!skip && depth > 1 && name != u"g" && !shapes.contains(name))
        return refuse(QStringLiteral("has a <%1>, which icons can't use").arg(shown(name)));

    node->name = name;
    Inherited own = parent;
    QMap<QString, QString> props;
    if (!skip && declarations(name, xml.attributes(), &props) == Read::Refused)
        return Read::Refused;
    if (!skip && props.value(QStringLiteral("display")).trimmed().toLower() == u"none")
        skip = true;
    const QString visibility = props.value(QStringLiteral("visibility")).trimmed().toLower();
    if (!skip && !visibility.isEmpty() && visibility != u"visible" && visibility != u"inherit")
        return refuse(QStringLiteral("hides parts with 'visibility'"));

    if (!skip && depth == 1) {
        // Renderers place it differently (browsers around its middle, in pixels).
        if (props.contains(QStringLiteral("transform")))
            return refuse(QStringLiteral("has a 'transform' on its <svg>; put it on a <g> inside"));
        const QString box = props.value(QStringLiteral("viewBox"));
        QList<double> v;
        qsizetype i = 0;
        QStringView s(box);
        skipSpaces(s, i);
        while (i < s.size() && v.size() < 5) {
            double n = 0;
            if (!readNumber(s, i, &n))
                break;
            v << n;
            skipSeparator(s, i);
        }
        if (box.isEmpty()) {
            const std::optional<double> w = lengthOf(props.value(QStringLiteral("width")));
            const std::optional<double> h = lengthOf(props.value(QStringLiteral("height")));
            if (w && h)
                v = { 0, 0, *w, *h };
        } else if (i != s.size()) {
            v.clear();
        }
        if (v.size() != 4 || v[2] <= 0 || v[3] <= 0)
            return refuse(QStringLiteral("has no 'viewBox' it can read"));
        if (v[2] > maxViewBoxSide || v[3] > maxViewBoxSide)
            return refuse(QStringLiteral("has a 'viewBox' larger than %1").arg(number(maxViewBoxSide)));
        m_viewBox = QRectF(v[0], v[1], v[2], v[3]);
        // As large as the icon it replaces, in its own proportions.
        const double scale = std::min(m_size.width() / v[2], m_size.height() / v[3]);
        if (!qIsFinite(scale) || v[2] * scale < 1 || v[3] * scale < 1)
            return refuse(QStringLiteral("has a 'viewBox' too small or too narrow to draw"));
        node->attributes.append({ QStringLiteral("width"), number(v[2] * scale) });
        node->attributes.append({ QStringLiteral("height"), number(v[3] * scale) });
        node->attributes.append({ QStringLiteral("viewBox"), QStringList{ number(v[0]), number(v[1]),
                                                                          number(v[2]), number(v[3]) }
                                                                 .join(u' ') });
        // SVG fills black where nothing says; an icon fills in its colour.
        if (props.value(QStringLiteral("fill"), QStringLiteral("inherit")).trimmed().toLower() == u"inherit")
            props.insert(QStringLiteral("fill"), QStringLiteral("currentColor"));
    }

    std::optional<QString> matrix;
    if (!skip) {
        QTransform t;
        if (props.contains(QStringLiteral("transform"))) {
            const std::optional<QTransform> read = transformOf(props.value(QStringLiteral("transform")));
            if (!read)
                return refuse(QStringLiteral("<%1> has a 'transform' it can't use").arg(name));
            t = *read;
            own.ctm = t * parent.ctm;
            if (!withinScale(own.ctm))
                return refuse(QStringLiteral("<%1> has 'transform's that together scale or move it too far").arg(name));
        }
        if (!t.isIdentity())
            matrix = matrixOf(t);
        if (shapes.contains(name)) {
            const Read r = geometry(name, props, own.ctm, node);
            if (r == Read::Refused)
                return r;
            if (r == Read::Skip)
                skip = true;
        }
    }
    if (!skip) {
        for (const QString& key : presentation())
            if (props.contains(key) && !presentationOut(key, props.value(key), &own, node))
                return Read::Refused;
        const auto opacityOut = [&](const QString& key, double shown, double* written) {
            shown = std::round(shown * 10000) / 10000;
            if (shown != *written) {
                node->attributes.append({ key, number(shown) });
                *written = shown;
            }
        };
        opacityOut(QStringLiteral("fill-opacity"), own.fillAlpha * own.fillOpacity, &own.fillWritten);
        opacityOut(QStringLiteral("stroke-opacity"), own.strokeAlpha * own.strokeOpacity, &own.strokeWritten);
        if (matrix)
            node->attributes.append({ QStringLiteral("transform"), *matrix });
        if (m_ignored)
            for (const QString& key : unsupported()) {
                const QString v = props.value(key).trimmed().toLower();
                if (props.contains(key) && v != u"none" && !(key == u"paint-order" && v == u"normal")
                    && !m_ignored->contains(key))
                    m_ignored->append(key);
            }
    }

    while (!xml.atEnd()) {
        switch (xml.readNext()) {
        case QXmlStreamReader::StartElement: {
            Node child;
            const Read r = element(xml, depth + 1, skip, own, &child);
            if (r == Read::Refused)
                return r;
            // Shapes inside a shape draw nothing; a group's are kept.
            if (r == Read::Ok && !skip && name != u"svg" && name != u"g")
                continue;
            if (r == Read::Ok && !skip)
                node->children.append(child);
            break;
        }
        case QXmlStreamReader::EndElement:
            return skip ? Read::Skip : Read::Ok;
        case QXmlStreamReader::DTD:
        case QXmlStreamReader::EntityReference:
        case QXmlStreamReader::ProcessingInstruction:
            return refuse(QStringLiteral("has a DOCTYPE, an entity or a processing instruction"));
        default:
            break;
        }
    }
    return refuse(QStringLiteral("isn't well-formed XML"));
}

void write(QXmlStreamWriter& out, const Node& node)
{
    out.writeStartElement(node.name);
    for (const auto& [key, value] : node.attributes)
        out.writeAttribute(key, value);
    for (const Node& child : node.children)
        write(out, child);
    out.writeEndElement();
}

QByteArray Reader::run(const QString& svg, QString* problem)
{
    QXmlStreamReader xml(svg);
    Node root;
    bool seen = false;
    while (!xml.atEnd() && m_problem.isEmpty()) {
        switch (xml.readNext()) {
        case QXmlStreamReader::StartElement:
            if (element(xml, 1, false, Inherited(), &root) != Read::Ok && m_problem.isEmpty())
                m_problem = QStringLiteral("isn't an <svg>");
            seen = true;
            break;
        case QXmlStreamReader::DTD:
        case QXmlStreamReader::EntityReference:
        case QXmlStreamReader::ProcessingInstruction:
            m_problem = QStringLiteral("has a DOCTYPE, an entity or a processing instruction");
            break;
        default:
            break;
        }
    }
    if (m_problem.isEmpty() && (xml.hasError() || !seen))
        m_problem = QStringLiteral("isn't well-formed XML");
    QByteArray bytes;
    if (m_problem.isEmpty()) {
        QXmlStreamWriter out(&bytes);
        out.writeDefaultNamespace(kSvgNs);
        write(out, root);
        // Read again on every load, under the same limit.
        if (bytes.size() > maxSharedBytes)
            m_problem = QStringLiteral("is larger than %1 KiB once written again").arg(maxSharedBytes / 1024);
    }
    if (!m_problem.isEmpty()) {
        if (problem)
            *problem = m_problem;
        return {};
    }
    return bytes;
}

struct Published
{
    QMutex mutex;
    QHash<QString, QByteArray> icons;
};
Published& published()
{
    static Published p;
    return p;
}

} // namespace

QStringList Logos::ThemeIcons::names()
{
    QStringList out;
    for (const Icon& icon : kIcons)
        out << QLatin1String(icon.name);
    return out;
}

QStringList Logos::ThemeIcons::fixedNames()
{
    return { QStringLiteral("logosStorage"), QStringLiteral("github") };
}

QColor Logos::ThemeIcons::colourOf(const QString& name)
{
    const Icon* icon = iconNamed(name);
    return icon ? QColor::fromRgba(icon->colour) : QColor();
}

QSizeF Logos::ThemeIcons::sizeOf(const QString& name)
{
    const Icon* icon = iconNamed(name);
    return icon ? QSizeF(icon->width, icon->height) : QSizeF();
}

QByteArray Logos::ThemeIcons::sanitized(const QString& svg, const QString& name, QString* problem,
                                        QStringList* ignored)
{
    QString why;
    if (!iconNamed(name))
        why = QStringLiteral("isn't an icon a theme can replace");
    else if (svg.toUtf8().size() > maxSharedBytes)
        why = QStringLiteral("is larger than %1 KiB").arg(maxSharedBytes / 1024);
    if (!why.isEmpty()) {
        if (problem)
            *problem = why;
        return {};
    }
    Reader reader(colourOf(name), sizeOf(name), ignored);
    return reader.run(svg, problem);
}

QImage Logos::ThemeIcons::render(const QByteArray& svg, const QSize& size)
{
    QSvgRenderer renderer;
#if QT_VERSION >= QT_VERSION_CHECK(6, 7, 0)
    renderer.setOptions(QtSvg::Tiny12FeaturesOnly);
    renderer.setAnimationEnabled(false);
#endif
    if (!renderer.load(svg) || !renderer.isValid())
        return {};
    const QSizeF box = renderer.viewBoxF().size();
    if (box.isEmpty())
        return {};
    QSizeF fitted = renderer.defaultSize();
    if (size.width() > 0 && size.height() > 0)
        fitted = box.scaled(QSizeF(size), Qt::KeepAspectRatio);
    else if (size.width() > 0)
        fitted = QSizeF(size.width(), size.width() * box.height() / box.width());
    else if (size.height() > 0)
        fitted = QSizeF(size.height() * box.width() / box.height(), size.height());
    if (fitted.width() > maxDrawnSide || fitted.height() > maxDrawnSide)
        fitted = fitted.scaled(QSizeF(maxDrawnSide, maxDrawnSide), Qt::KeepAspectRatio);
    const QSize pixels(std::max(1, int(std::ceil(fitted.width() - 0.001))),
                       std::max(1, int(std::ceil(fitted.height() - 0.001))));
    QImage image(pixels, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    QPainter painter(&image);
    painter.setRenderHint(QPainter::Antialiasing);
    renderer.render(&painter, QRectF(QPointF(0, 0), fitted));
    painter.end();
    return image;
}

bool Logos::ThemeIcons::drawsSomething(const QByteArray& svg)
{
    constexpr int kSide = 48;
    const QImage image = render(svg, QSize(kSide, kSide));
    if (image.isNull())
        return false;
    // At least 1% of the square: more than a speck.
    int shown = 0;
    for (int y = 0; y < image.height(); ++y) {
        const QRgb* line = reinterpret_cast<const QRgb*>(image.constScanLine(y));
        for (int x = 0; x < image.width(); ++x)
            if (qAlpha(line[x]) >= 64)
                ++shown;
    }
    return shown * 100 >= kSide * kSide;
}

QString Logos::ThemeIcons::keyOf(const QByteArray& svg)
{
    return QString::fromLatin1(QCryptographicHash::hash(svg, QCryptographicHash::Sha256).toHex().left(32));
}

void Logos::ThemeIcons::publish(const QHash<QString, QByteArray>& icons)
{
    Published& p = published();
    QMutexLocker lock(&p.mutex);
    p.icons = icons;
}

// Off the GUI thread, even for an Image that isn't asynchronous.
Logos::ThemeIcons::Provider::Provider()
    : QQuickImageProvider(QQuickImageProvider::Image, QQmlImageProviderBase::ForceAsynchronousImageLoading)
{
}

QImage Logos::ThemeIcons::Provider::requestImage(const QString& id, QSize* size, const QSize& requestedSize)
{
    // The whole id: a plain `$` also matches before a final newline.
    static const QRegularExpression key(QRegularExpression::anchoredPattern(QStringLiteral("[0-9a-f]{32}")));
    QByteArray svg;
    if (key.match(id).hasMatch()) {
        Published& p = published();
        QMutexLocker lock(&p.mutex);
        svg = p.icons.value(id);
    }
    const QImage image = svg.isEmpty() ? QImage() : render(svg, requestedSize);
    if (size)
        *size = image.size();
    return image;
}
