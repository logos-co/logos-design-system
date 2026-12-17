#include "ThemePicture.h"
#include "ThemeFiles.h"
#include "ThemeStore.h"

#include <QBuffer>
#include <QColorSpace>
#include <QCryptographicHash>
#include <QImageReader>
#include <QImageWriter>
#include <QLoggingCategory>
#include <QMutex>
#include <QPainter>
#include <QRegularExpression>
#include <QSet>
#include <QWaitCondition>

#include <atomic>
#include <cmath>

Q_LOGGING_CATEGORY(lcThemePicture, "logos.theme.picture")

const QString Logos::ThemePicture::fileName = QStringLiteral("background.jpg");

namespace {

const QByteArray kPngMagic("\x89PNG\r\n\x1a\n", 8);
const QByteArray kJpegMagic("\xFF\xD8\xFF", 3);

// Every start-of-scan marker in the file, wherever it is: the decoder may
// read segments that a walk of them wouldn't (a length under 2, stray
// bytes), so count them all. One inside a thumbnail or a profile counts too.
qsizetype jpegScans(const QByteArray& b)
{
    return b.count(QByteArrayView("\xFF\xDA", 2));
}

// The chunks that draw the picture, in order; the rest (text, which the
// decoder would inflate, EXIF, animation) never reach it. Empty, with
// `problem` set, if the chunks can't be walked or the profile is too big.
QByteArray pngPicture(const QByteArray& b, QString* problem)
{
    *problem = QStringLiteral("can't be read");
    static const QList<QByteArray> kept = { "IHDR", "PLTE", "IDAT", "IEND", "tRNS", "gAMA", "cHRM",
                                            "sRGB", "iCCP" };
    QByteArray out = b.left(kPngMagic.size());
    qsizetype i = kPngMagic.size();
    while (i + 12 <= b.size()) {
        const quint32 length = (quint32(uchar(b.at(i))) << 24) | (uchar(b.at(i + 1)) << 16)
                               | (uchar(b.at(i + 2)) << 8) | uchar(b.at(i + 3));
        if (length > quint32(b.size() - i - 12))
            return {};
        const QByteArray type = b.mid(i + 4, 4);
        if (out.size() == kPngMagic.size() && type != "IHDR")
            return {};
        if (type == "iCCP" && length > quint32(Logos::ThemePicture::maxProfileBytes)) {
            *problem = QStringLiteral("has a colour profile over %1 KiB")
                           .arg(Logos::ThemePicture::maxProfileBytes / 1024);
            return {};
        }
        if (kept.contains(type))
            out += b.mid(i, 12 + length);
        i += 12 + length;
        if (type == "IEND")
            return out;
    }
    return {};
}

// `bytes` as the decoder may see them, after the checks that need no
// decoding; `size` from the header. Empty, with `problem` set, if refused.
QByteArray checked(const QByteArray& bytes, const QByteArray& format, QSize* size, QString* problem)
{
    using namespace Logos::ThemePicture;
    const bool png = format == "png";
    if (!bytes.startsWith(png ? kPngMagic : kJpegMagic)) {
        *problem = QStringLiteral("isn't a %1 picture").arg(png ? "PNG" : "JPEG");
        return {};
    }
    QByteArray seen = bytes;
    if (png) {
        seen = pngPicture(bytes, problem);
        if (seen.isEmpty())
            return {};
    } else if (const qsizetype scans = jpegScans(bytes); scans > maxJpegScans) {
        *problem = QStringLiteral("has %1 scans; at most %2").arg(scans).arg(maxJpegScans);
        return {};
    }
    QBuffer buffer(&seen);
    buffer.open(QIODevice::ReadOnly);
    QImageReader reader(&buffer, format);
    reader.setAutoDetectImageFormat(false);
    reader.setDecideFormatFromContent(false);
    *size = reader.size();
    if (!size->isValid() || size->isEmpty()) {
        *problem = QStringLiteral("can't be read");
        return {};
    }
    if (size->width() > maxSide || size->height() > maxSide) {
        *problem = QStringLiteral("is %1 × %2 pixels; at most %3 a side")
                       .arg(size->width()).arg(size->height()).arg(maxSide);
        return {};
    }
    return seen;
}

QMutex& infoLock()
{
    static QMutex lock;
    return lock;
}

// The pictures the provider made, shared by every view that asks for one at
// that size: decoded once, one copy in memory. A read under way is waited
// for, not started again.
struct Kept
{
    QString theme;
    QString id;          // <theme>/<key>
    QSize requested;
    QImage image;
    QSize upright;
};
struct Memo
{
    QMutex lock;
    QWaitCondition done;
    QList<Kept> kept;    // last asked for first; a window per screen at most asks two sizes
    QSet<QString> reading;
    // Moves when themes are read again or another is shown: a read started
    // before isn't kept.
    quint64 generation = 0;
};
Memo& memo()
{
    static Memo m;
    return m;
}
constexpr int keptAtMost = 2;

QString memoKey(const QString& id, const QSize& requested)
{
    return id + QLatin1Char('@') + QString::number(requested.width()) + QLatin1Char('x')
        + QString::number(requested.height());
}

QHash<QString, Logos::ThemePicture::Info>& infos()
{
    static QHash<QString, Logos::ThemePicture::Info> map;
    return map;
}

} // namespace

QByteArray Logos::ThemePicture::fromDataUrl(const QString& url, QByteArray* format,
                                            QString* problem)
{
    static const QRegularExpression head(QStringLiteral("^data:image/(jpeg|png);base64,"));
    const QRegularExpressionMatch m = head.match(url);
    if (!m.hasMatch()) {
        *problem = QStringLiteral("must be \"data:image/jpeg;base64,…\" or \"data:image/png;base64,…\"");
        return {};
    }
    *format = m.captured(1).toLatin1();
    QByteArray text = url.mid(m.capturedLength()).toLatin1();
    text.removeIf([](char c) { return c == ' ' || c == '\n' || c == '\r' || c == '\t'; });
    const auto decoded = QByteArray::fromBase64Encoding(text, QByteArray::AbortOnBase64DecodingErrors);
    // The same text back: no missing padding, no stray bits, nothing that
    // reads two ways.
    if (text.isEmpty() || text.size() % 4 != 0 || !decoded
        || decoded.decoded.toBase64() != text) {
        *problem = QStringLiteral("isn't valid base64");
        return {};
    }
    return decoded.decoded;
}

bool Logos::ThemePicture::inspect(const QByteArray& bytes, const QByteArray& format, QSize* size,
                                  QString* problem)
{
    return !checked(bytes, format, size, problem).isEmpty();
}

QImage Logos::ThemePicture::decode(const QByteArray& bytes, const QByteArray& format,
                                   const QSize& cover, QString* problem, QSize* upright)
{
    QSize size;
    QByteArray seen = checked(bytes, format, &size, problem);
    if (seen.isEmpty())
        return {};
    QBuffer buffer(&seen);
    buffer.open(QIODevice::ReadOnly);
    QImageReader reader(&buffer, format);
    reader.setAutoDetectImageFormat(false);
    reader.setDecideFormatFromContent(false);
    // A phone's photo is turned as it was taken; the copy keeps no EXIF.
    reader.setAutoTransform(true);
    const QSize turned = reader.transformation() & QImageIOHandler::TransformationRotate90
                             ? size.transposed() : size;
    if (upright)
        *upright = turned;
    if (cover.isValid() && !cover.isEmpty()) {
        const double scale = std::max(double(cover.width()) / turned.width(),
                                      double(cover.height()) / turned.height());
        if (scale < 1) {
            const QSize scaled(std::max(1, int(std::ceil(size.width() * scale))),
                               std::max(1, int(std::ceil(size.height() * scale))));
            reader.setScaledSize(scaled);
        }
    }
    QImage image = reader.read();
    if (image.isNull())
        *problem = QStringLiteral("can't be read: %1").arg(reader.errorString());
    return image;
}

QImage Logos::ThemePicture::flattened(QImage image, const QColor& backing)
{
    image.convertTo(QImage::Format_ARGB32);
    if (image.colorSpace().isValid() && image.colorSpace() != QColorSpace(QColorSpace::SRgb))
        image.convertToColorSpace(QColorSpace(QColorSpace::SRgb));
    // A new image takes the pixels only: none of the text, EXIF or profile
    // that the writer would otherwise keep.
    QImage plain(image.size(), QImage::Format_RGB32);
    QColor under = backing;
    under.setAlpha(255);
    plain.fill(under);
    QPainter painter(&plain);
    painter.drawImage(0, 0, image);
    painter.end();
    return plain;
}

QByteArray Logos::ThemePicture::toJpeg(const QImage& image, qint64 maxBytes)
{
    // Lower quality only where the picture wouldn't fit.
    for (int quality = 90; quality >= 50; quality -= 10) {
        QByteArray out;
        QBuffer buffer(&out);
        buffer.open(QIODevice::WriteOnly);
        QImageWriter writer(&buffer, "jpeg");
        writer.setQuality(quality);
        if (!writer.write(image))
            return {};
        if (out.size() <= maxBytes)
            return out;
    }
    return {};
}

QImage Logos::ThemePicture::tinted(QImage image, const QColor& tint, double strength)
{
    image.convertTo(QImage::Format_RGB32);
    // By hand, as pictureTintStrength() reckons it: a painter rounds otherwise.
    const int a = alphaOf(strength);
    for (int y = 0; y < image.height(); ++y) {
        auto* line = reinterpret_cast<QRgb*>(image.scanLine(y));
        for (int x = 0; x < image.width(); ++x)
            line[x] = qRgb(mixed(qRed(line[x]), tint.red(), a), mixed(qGreen(line[x]), tint.green(), a),
                           mixed(qBlue(line[x]), tint.blue(), a));
    }
    return image;
}

void Logos::ThemePicture::publish(const QHash<QString, Info>& pictures)
{
    {
        const QMutexLocker locker(&infoLock());
        infos() = pictures;
    }
    // A kept picture goes with its theme, or with the file or colours it was
    // made from (its key).
    const QMutexLocker locker(&memo().lock);
    ++memo().generation;
    memo().kept.removeIf([&](const Kept& k) {
        const auto it = pictures.constFind(k.theme);
        return it == pictures.cend() || k.id != k.theme + QLatin1Char('/') + it->key;
    });
}

namespace {
std::atomic<void (*)()> foundHook { nullptr };
}

void Logos::ThemePicture::setFoundHookForTests(void (*hook)())
{
    foundHook = hook;
}

void Logos::ThemePicture::keepOnly(const QString& theme)
{
    const QMutexLocker locker(&memo().lock);
    ++memo().generation;
    memo().kept.removeIf([&](const Kept& k) { return k.theme != theme; });
}

bool Logos::ThemePicture::lookup(const QString& id, Info* info)
{
    const QMutexLocker locker(&infoLock());
    const auto it = infos().constFind(id);
    if (it == infos().cend())
        return false;
    *info = *it;
    return true;
}

Logos::ThemePicture::Provider::Provider()
    : QQuickImageProvider(QQuickImageProvider::Image,
                          QQuickImageProvider::ForceAsynchronousImageLoading)
{
}

QImage Logos::ThemePicture::Provider::requestImage(const QString& id, QSize* size,
                                                   const QSize& requestedSize)
{
    Memo& m = memo();
    // Before the lookup: themes read again or another shown after it, and
    // what it found may be outdated, so the picture read with it isn't kept.
    quint64 generation = 0;
    {
        const QMutexLocker locker(&m.lock);
        generation = m.generation;
    }
    const QString theme = id.section(QLatin1Char('/'), 0, 0);
    Info info;
    if (!lookup(theme, &info)) {
        qCWarning(lcThemePicture, "no picture for theme '%s'", qPrintable(theme.left(64)));
        return {};
    }
    // An older URL: its picture was tinted otherwise, and a cache would keep
    // this one under it.
    if (id.section(QLatin1Char('/'), 1) != info.key) {
        qCWarning(lcThemePicture, "skipping an old URL of theme '%s'", qPrintable(theme));
        return {};
    }
    if (const auto hook = foundHook.load())
        hook();
    const QString key = memoKey(id, requestedSize);
    {
        QMutexLocker locker(&m.lock);
        for (;;) {
            for (qsizetype i = 0; i < m.kept.size(); ++i) {
                if (m.kept.at(i).id == id && m.kept.at(i).requested == requestedSize) {
                    m.kept.move(i, 0);
                    if (size)
                        *size = m.kept.first().upright;
                    return m.kept.first().image;
                }
            }
            if (!m.reading.contains(key))
                break;
            m.done.wait(&m.lock);
        }
        m.reading.insert(key);
    }
    QSize upright;
    const QImage image = read(info, requestedSize, &upright);
    {
        const QMutexLocker locker(&m.lock);
        m.reading.remove(key);
        // Unless themes were read again or another shown meanwhile.
        if (!image.isNull() && generation == m.generation) {
            m.kept.prepend({ theme, id, requestedSize, image, upright });
            while (m.kept.size() > keptAtMost)
                m.kept.removeLast();
        }
        m.done.wakeAll();
    }
    if (size)
        *size = upright;
    return image;
}

QImage Logos::ThemePicture::Provider::read(const Info& info, const QSize& requestedSize,
                                           QSize* size)
{
    // Read again, as install read it: it may have changed since.
    ThemeFiles::Problem problem;
    const QByteArray bytes = ThemeFiles::read(info.path, maxFileBytes, false, &problem);
    if (problem != ThemeFiles::Problem::None || bytes.size() > maxFileBytes) {
        qCWarning(lcThemePicture, "skipping %s: %s", qPrintable(info.path),
                  problem != ThemeFiles::Problem::None ? qPrintable(ThemeFiles::describe(problem))
                                                       : "larger than 8 MiB");
        return {};
    }
    if (!info.sha256.isEmpty()
        && QCryptographicHash::hash(bytes, QCryptographicHash::Sha256).toHex() != info.sha256) {
        qCWarning(lcThemePicture, "skipping %s: it changed since it was installed",
                  qPrintable(info.path));
        return {};
    }
    QString why;
    QSize upright;
    QImage image = decode(bytes, "jpeg", requestedSize, &why, &upright);
    if (image.isNull()) {
        qCWarning(lcThemePicture, "skipping %s: %s", qPrintable(info.path), qPrintable(why));
        return {};
    }
    // The stored strength, or more if this picture needs it.
    const double strength = ThemeStore::pictureTintStrength(image, info.theme, info.tint,
                                                            info.strength);
    const QColor tint = info.tint.isValid()
        ? info.tint : ThemeStore::pictureTint(info.theme.value("palette").toMap());
    image = tinted(image, tint, strength);
    // The picture's own size, as Qt asks; the image may be smaller.
    *size = upright;
    return image;
}
