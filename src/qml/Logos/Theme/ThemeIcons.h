#pragma once

#include <QByteArray>
#include <QColor>
#include <QHash>
#include <QImage>
#include <QQuickImageProvider>
#include <QSize>
#include <QSizeF>
#include <QString>
#include <QStringList>

// A theme's icon pack (docs/themes.md, "Icons"): each SVG read by the design
// system itself, kept only as plain shapes and written again, then drawn by
// Qt SVG. Internal: not installed with the public headers.
namespace Logos::ThemeIcons {

// One icon's SVG, as shared.
constexpr qsizetype maxSharedBytes = 16 * 1024;
constexpr int maxElements = 256;
constexpr int maxDepth = 16;
// Path segments and polyline points, all shapes of one icon together.
constexpr int maxSegments = 2048;
constexpr double maxCoordinate = 100000;
constexpr double maxViewBoxSide = 4096;
// The longest side an icon is drawn at.
constexpr int maxDrawnSide = 1024;

// The LogosIcons names a pack may replace, in LogosIcons' order.
QStringList names();
// Names a pack may not replace: the download sources.
QStringList fixedNames();
// The colour `name`'s own icon draws in, which its replacement is painted
// in, so whatever a view does to the icon (a tint, a brightness) does the
// same to the pack's. Invalid for a name not in names().
QColor colourOf(const QString& name);
// The size `name`'s own icon is drawn at when no size is asked for; its
// replacement fits in it. Invalid for a name not in names().
QSizeF sizeOf(const QString& name);

// `svg` as only plain shapes, in `name`'s colour and size, written again:
// none of its own text reaches Qt SVG. Empty, with `problem` set, if it is
// refused. `ignored` gets the parts that change how it draws but were left
// out. Reading what it returns again gives the same.
QByteArray sanitized(const QString& svg, const QString& name, QString* problem,
                     QStringList* ignored = nullptr);

// A sanitized() icon drawn to fit `size`, in its own proportions; at most
// maxDrawnSide each way. Null if it can't be drawn.
QImage render(const QByteArray& svg, const QSize& size);
// Whether it draws anything that shows at 48 × 48.
bool drawsSomething(const QByteArray& svg);

// image://logos-icons/<key>: a published icon, by a hash of what it draws,
// so a changed icon gets a new URL past every image cache.
constexpr const char* providerName = "logos-icons";
QString keyOf(const QByteArray& svg);
// The icons of every listed theme, by key, for the provider's threads.
void publish(const QHash<QString, QByteArray>& icons);

class Provider : public QQuickImageProvider
{
public:
    Provider();
    QImage requestImage(const QString& id, QSize* size, const QSize& requestedSize) override;
};

} // namespace Logos::ThemeIcons
