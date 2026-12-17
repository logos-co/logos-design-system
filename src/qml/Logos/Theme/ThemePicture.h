#pragma once

#include <QByteArray>
#include <QColor>
#include <QHash>
#include <QImage>
#include <QQuickImageProvider>
#include <QSize>
#include <QString>
#include <QVariantMap>

#include <algorithm>

class QQmlEngine;

// A theme's background picture (docs/themes.md, "Pictures"): reading it from
// a shared theme.json, decoding it with one decoder only, within limits, and
// storing the pixels alone. Internal: not installed with the public headers.
namespace Logos::ThemePicture {

// A shared theme.json, the picture inside it.
constexpr qint64 maxSharedBytes = 6 * 1024 * 1024;
// An installed background.jpg.
constexpr qint64 maxFileBytes = 8 * 1024 * 1024;
constexpr int maxSide = 3840;
// A progressive JPEG has about ten; each is a pass over the whole picture.
// Every start-of-scan marker in the file counts.
constexpr int maxJpegScans = 32;
// A PNG's colour profile, compressed; the decoder inflates it.
constexpr int maxProfileBytes = 64 * 1024;

// The picture's file in an installed theme's folder.
extern const QString fileName;

// The bytes of "data:image/jpeg;base64,…" or "data:image/png;base64,…", and
// "jpeg" or "png" in `format`. Whitespace in the base64 is skipped; anything
// else that isn't canonical base64 is refused. Empty, with `problem` set,
// if it can't be read.
QByteArray fromDataUrl(const QString& url, QByteArray* format, QString* problem);

// Checks what can be checked without decoding: the format's magic bytes,
// JPEG scans, PNG chunks, and the size in the header, given in `size`.
// False, with `problem` set, if the picture is refused. A PNG's decoder sees
// only the chunks that draw it: no text, EXIF or animation.
bool inspect(const QByteArray& bytes, const QByteArray& format, QSize* size, QString* problem);

// Decoded by `format`'s decoder only, after inspect(). With `cover` valid,
// scaled down to the smallest size that still covers it. Null, with
// `problem` set, if it can't be. `upright` gets its size before scaling,
// turned as it is shown.
QImage decode(const QByteArray& bytes, const QByteArray& format, const QSize& cover,
              QString* problem, QSize* upright = nullptr);

// The pixels alone, in sRGB, laid over `backing` where they're see-through:
// no text, EXIF or colour profile comes along.
QImage flattened(QImage image, const QColor& backing);
// As JPEG, at quality 90, or lower down to 50 to fit `maxBytes`. Empty if
// it doesn't fit.
QByteArray toJpeg(const QImage& image, qint64 maxBytes = maxFileBytes);

// `image` under `tint` at `strength`, as the host shows it: each channel
// mixed() with the tint's at alphaOf(strength).
QImage tinted(QImage image, const QColor& tint, double strength);
constexpr int alphaOf(double strength)
{
    return int(std::clamp(strength, 0.0, 1.0) * 255 + 0.5);
}
constexpr int mixed(int from, int to, int alpha)
{
    return (from * (255 - alpha) + to * alpha + 127) / 255;
}

// What the image provider needs of an installed theme's picture.
struct Info
{
    QString path;
    QByteArray sha256;      // hex; for a folder made by hand, of the file as loaded
    QString key;            // for the URL: changes with the file, tint and colours
    QColor tint;            // invalid: the palette's background
    double strength = 0;
    QVariantMap theme;      // its palette, gradients and components, as read
};
// The pictures of the listed themes, by id, for the provider's threads.
// What the provider kept of a theme gone, or of an older file or colours,
// is dropped.
void publish(const QHash<QString, Info>& pictures);
bool lookup(const QString& id, Info* info);
// Drop what the provider kept of every theme but `theme`, the one shown.
void keepOnly(const QString& theme);
// Tests only: called on the provider's thread once it has found a theme's
// picture, before reading it. nullptr for none.
void setFoundHookForTests(void (*hook)());

// image://logos-theme/<id>/<key>: the theme's picture, tinted, scaled to
// cover the requested size, off the GUI thread. Read and checked once for
// each size; every view asking for that size then gets the same image, so
// it is in memory once. Kept until another theme is shown, or until the
// themes are read again with its file, tint or colours changed: a file
// swapped behind an unchanged theme.json shows as first read until then.
constexpr const char* providerName = "logos-theme";
class Provider : public QQuickImageProvider
{
public:
    Provider();
    QImage requestImage(const QString& id, QSize* size, const QSize& requestedSize) override;

private:
    static QImage read(const Info& info, const QSize& requestedSize, QSize* size);
};

} // namespace Logos::ThemePicture
