#include <QtQuickTest>
#include <QBuffer>
#include <QColorSpace>
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDataStream>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QImageReader>
#include <QImageWriter>
#include <QKeyEvent>
#include <QLinearGradient>
#include <QLoggingCategory>
#include <QRadialGradient>
#include <QRegularExpression>
#include <QPainter>
#include <QProcess>
#include <QQuickStyle>
#include <QSettings>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QQuickItem>
#include <QtQml/qqml.h>

#include <QDebug>
#include <memory>
#include <QQmlComponent>
#include <QMutex>
#include <QQmlEngine>
#include <QQuickImageProvider>
#include <QTest>
#include <QRandomGenerator>
#include <ThemeFiles.h>
#include <ThemeIcons.h>
#include <ThemeManager.h>
#include <ThemePicture.h>
#include <ThemeStore.h>
#include <QSet>

#include <algorithm>
#include <atomic>
#include <thread>
#include <vector>

#ifndef Q_OS_WIN
#include <sys/stat.h>
#endif

#ifndef QUICK_TEST_SOURCE_DIR
#define QUICK_TEST_SOURCE_DIR ""
#endif

// Whether a qrc: URL names a file that ships, for tst_LogosIcons.qml: the
// test binary has no SVG image plugin, so an Image can't tell.
class Resources : public QObject
{
    Q_OBJECT
public:
    Q_INVOKABLE bool exists(const QUrl& url) const
    {
        return url.scheme() == QLatin1String("qrc") && QFile::exists(QLatin1Char(':') + url.path());
    }
};

// A key held down, which QtTest's keyPress can't do: every repeat is a release
// and a press of its own, as X11 and Wayland send it.
class HeldKey : public QObject
{
    Q_OBJECT
public:
    Q_INVOKABLE void hold(QObject* window, int key, int repeats) const
    {
        send(window, QEvent::KeyPress, key, false);
        for (int i = 0; i < repeats; ++i) {
            send(window, QEvent::KeyRelease, key, true);
            send(window, QEvent::KeyPress, key, true);
        }
        send(window, QEvent::KeyRelease, key, false);
    }

private:
    static void send(QObject* window, QEvent::Type type, int key, bool repeat)
    {
        QKeyEvent event(type, key, Qt::NoModifier, QString(), repeat);
        QCoreApplication::sendEvent(window, &event);
    }
};

// image://recording/…: notes the size it is asked for, for
// tst_ScreenPixels.qml, and gives a grey picture of that size.
class RecordingProvider : public QQuickImageProvider
{
public:
    RecordingProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}
    QImage requestImage(const QString&, QSize* size, const QSize& requestedSize) override
    {
        {
            const QMutexLocker locker(&lock());
            asked() = requestedSize;
        }
        QImage image(requestedSize.isValid() ? requestedSize : QSize(40, 40), QImage::Format_RGB32);
        image.fill(Qt::gray);
        if (size)
            *size = image.size();
        return image;
    }
    static QSize lastAsked()
    {
        const QMutexLocker locker(&lock());
        return asked();
    }

private:
    static QMutex& lock() { static QMutex m; return m; }
    static QSize& asked() { static QSize s; return s; }
};

// C++-only theme API for tst_ThemeRegistry.qml.
class ThemeTestHelper : public QObject
{
    Q_OBJECT
public:
    explicit ThemeTestHelper(const QString& installDir) : m_installDir(installDir) {}

    Q_INVOKABLE QVariantMap parse(const QString& json, bool strict = false) const
    {
        return Logos::ThemeStore::parseDocument(json.toUtf8(), strict
            ? Logos::ThemeStore::Validation::Strict : Logos::ThemeStore::Validation::Lenient);
    }
    // Removes the installed themes and whatever a test planted there (a
    // link without following it), not the saved choice.
    Q_INVOKABLE void clearInstalled() const
    {
        for (const QString& name : installedEntries()) {
            const QFileInfo entry(m_installDir + QLatin1Char('/') + name);
            if (entry.isDir() && !Logos::ThemeFiles::isLink(entry))
                QDir(entry.filePath()).removeRecursively();
            else if (!QFile::remove(entry.filePath()))
                QDir().rmdir(entry.filePath());     // a junction on Windows
        }
        Logos::ThemeStore::instance()->rescan();
    }
    // Every name in the install folder, hidden ones too, but the saved choice.
    Q_INVOKABLE QStringList installedEntries() const
    {
        QStringList names = QDir(m_installDir).entryList(
            QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot, QDir::Name);
        names.removeAll(QStringLiteral("theme.ini"));
        return names;
    }
    // For the file tests: `rel` in the install folder, `outside(rel)` in a
    // folder beside it that no theme may touch.
    Q_INVOKABLE QString installed(const QString& rel) const { return m_installDir + QLatin1Char('/') + rel; }
    Q_INVOKABLE QString outside(const QString& rel) const { return m_outside.path() + QLatin1Char('/') + rel; }
    Q_INVOKABLE QUrl url(const QString& path) const { return QUrl::fromLocalFile(path); }
    Q_INVOKABLE QString urlPath(const QUrl& url) const { return url.toLocalFile(); }
    Q_INVOKABLE bool writeFile(const QString& path, const QString& text) const
    {
        QDir().mkpath(QFileInfo(path).absolutePath());
        QFile f(path);
        return f.open(QIODevice::WriteOnly | QIODevice::Truncate) && f.write(text.toUtf8()) >= 0;
    }
    Q_INVOKABLE QString readFile(const QString& path) const
    {
        QFile f(path);
        return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
    }
    Q_INVOKABLE bool exists(const QString& path) const { return QFileInfo::exists(path); }
    // A file's modification time in ms since the epoch, and set back to one.
    Q_INVOKABLE double modified(const QString& path) const
    {
        return double(QFileInfo(path).lastModified().toMSecsSinceEpoch());
    }
    Q_INVOKABLE bool setModified(const QString& path, double msecs) const
    {
        QFile f(path);
        return f.open(QIODevice::ReadWrite)
            && f.setFileTime(QDateTime::fromMSecsSinceEpoch(qint64(msecs)), QFileDevice::FileModificationTime);
    }
    // A file or a link, not followed.
    Q_INVOKABLE bool removeFile(const QString& path) const { return QFile::remove(path); }
    Q_INVOKABLE bool isLink(const QString& path) const { return Logos::ThemeFiles::isLink(QFileInfo(path)); }
    // False where the platform can't make one for a test. On Windows, a
    // junction to a folder (no rights needed); not to a file.
    Q_INVOKABLE bool makeLink(const QString& path, const QString& target) const
    {
#ifdef Q_OS_WIN
        if (!QFileInfo(target).isDir())
            return false;
        QDir().mkpath(QFileInfo(path).absolutePath());
        return QProcess::execute(QStringLiteral("cmd"),
                                 { QStringLiteral("/c"), QStringLiteral("mklink"), QStringLiteral("/J"),
                                   QDir::toNativeSeparators(path), QDir::toNativeSeparators(target) }) == 0;
#else
        QDir().mkpath(QFileInfo(path).absolutePath());
        return QFile::link(target, path);
#endif
    }
    Q_INVOKABLE bool makeFifo(const QString& path) const
    {
#ifdef Q_OS_WIN
        Q_UNUSED(path)
        return false;
#else
        QDir().mkpath(QFileInfo(path).absolutePath());
        return ::mkfifo(QFile::encodeName(path).constData(), 0600) == 0;
#endif
    }
    // ThemeFiles, which install(), rescan() and remove() go through.
    Q_INVOKABLE QVariantMap readThemeFile(const QString& path, bool followLink) const
    {
        Logos::ThemeFiles::Problem problem;
        const QByteArray data = Logos::ThemeFiles::read(path, 16, followLink, &problem);
        return { { "data", QString::fromUtf8(data) }, { "problem", Logos::ThemeFiles::describe(problem) } };
    }
    Q_INVOKABLE bool removeThemeEntry(const QString& path) const { return Logos::ThemeFiles::remove(path); }
    // For the owner only; where the platform has no such right (Windows
    // folders, root), the change is ignored.
    Q_INVOKABLE bool setWritable(const QString& path, bool writable) const
    {
        // Qt keeps the owner's right while either flag is set.
        const QFileDevice::Permissions now = QFile::permissions(path);
        const QFileDevice::Permissions write = QFileDevice::WriteOwner | QFileDevice::WriteUser;
        return QFile::setPermissions(path, writable ? now | write : now & ~write);
    }
    // Where install() sets theme `id` aside while its new version goes in.
    Q_INVOKABLE QString replacedName(const QString& id) const
    {
        return Logos::ThemeFiles::replacedName(m_installDir, id);
    }
    // A host starting again on the same folder.
    Q_INVOKABLE void startAgain() const { Logos::ThemeManager again(m_installDir); }

    // ----- pictures (tst_ThemePictures.qml) -----
    // A `format` ("jpeg" or "png") picture as a data URL, `top` over its
    // upper half and `bottom` below. With `extras`, what a stored copy must
    // drop: texts, a Display P3 profile and, in a JPEG, an EXIF block.
    Q_INVOKABLE QString pictureUrl(const QString& format, int width, int height, const QColor& top,
                                   const QColor& bottom, bool extras = false) const
    {
        QImage image(width, height, QImage::Format_ARGB32);
        image.fill(bottom);
        {
            QPainter painter(&image);
            painter.setCompositionMode(QPainter::CompositionMode_Source);
            painter.fillRect(0, 0, width, height / 2, top);
        }
        if (extras) {
            image.setText(QStringLiteral("GPS"), QStringLiteral("51.50 N, 0.12 W"));
            image.setText(QStringLiteral("Comment"), QStringLiteral("taken at home"));
            image.setColorSpace(QColorSpace(QColorSpace::DisplayP3));
        }
        QByteArray bytes;
        QBuffer buffer(&bytes);
        buffer.open(QIODevice::WriteOnly);
        QImageWriter(&buffer, format.toLatin1()).write(image);
        if (extras && format == QLatin1String("jpeg")) {
            const QByteArray exif = QByteArray("Exif\0\0MM\0*\0\0\0\x08\0\0", 16);
            QByteArray app1("\xFF\xE1", 2);
            app1.append(char((exif.size() + 2) >> 8)).append(char((exif.size() + 2) & 0xFF)).append(exif);
            bytes.insert(2, app1);
        }
        return dataUrl(format, bytes);
    }
    // A JPEG with an EXIF orientation, as a phone stores a photo taken
    // sideways; 6 turns it a quarter clockwise.
    Q_INVOKABLE QString orientedJpegUrl(int width, int height, int orientation) const
    {
        QImage image(width, height, QImage::Format_RGB32);
        image.fill(QColor(0x30, 0x30, 0x30));
        QByteArray bytes;
        QBuffer buffer(&bytes);
        buffer.open(QIODevice::WriteOnly);
        QImageWriter(&buffer, "jpeg").write(image);
        // IFD0 with one SHORT entry, 0x0112 Orientation.
        QByteArray exif("Exif\0\0MM\0*\0\0\0\x08\0\x01\x01\x12\0\x03\0\0\0\x01", 24);
        exif.append(char(0)).append(char(orientation)).append(QByteArray(6, '\0'));
        QByteArray app1("\xFF\xE1", 2);
        app1.append(char((exif.size() + 2) >> 8)).append(char((exif.size() + 2) & 0xFF)).append(exif);
        bytes.insert(2, app1);
        return dataUrl(QStringLiteral("jpeg"), bytes);
    }
    // Squares of `a` and `b`, `square` pixels a side.
    Q_INVOKABLE QString checkerUrl(const QString& format, int width, int height, int square,
                                   const QColor& a, const QColor& b) const
    {
        QImage image(width, height, QImage::Format_RGB32);
        for (int y = 0; y < height; ++y)
            for (int x = 0; x < width; ++x)
                image.setPixelColor(x, y, (x / square + y / square) % 2 ? b : a);
        return encoded(format, image);
    }
    // Grey noise, which JPEG can't make small.
    Q_INVOKABLE QString noiseUrl(int width, int height) const
    {
        QImage image(width, height, QImage::Format_RGB32);
        QRandomGenerator random(7);
        for (int y = 0; y < height; ++y)
            for (int x = 0; x < width; ++x) {
                const int v = int(random.bounded(256));
                image.setPixel(x, y, qRgb(v, v, v));
            }
        return encoded(QStringLiteral("png"), image);
    }
    // The picture as install stores it, within `maxBytes`: its size, 0 if
    // it doesn't fit.
    Q_INVOKABLE qint64 storedSize(const QString& url, qint64 maxBytes) const
    {
        QByteArray format;
        QString problem;
        const QImage image = Logos::ThemePicture::decode(
            Logos::ThemePicture::fromDataUrl(url, &format, &problem), format, {}, &problem);
        return Logos::ThemePicture::toJpeg(Logos::ThemePicture::flattened(image, Qt::black), maxBytes).size();
    }
    // The texts a picture carries, as decode() reads it or, `raw`, as Qt does.
    Q_INVOKABLE QStringList decodedTexts(const QString& url, bool raw = false) const
    {
        QByteArray format;
        QString problem;
        const QByteArray bytes = Logos::ThemePicture::fromDataUrl(url, &format, &problem);
        return (raw ? QImage::fromData(bytes, format.constData())
                    : Logos::ThemePicture::decode(bytes, format, {}, &problem)).textKeys();
    }
    // A PNG with an empty chunk of type `first` before its header, and its
    // end chunk saying it is `endLength` bytes long.
    Q_INVOKABLE QString pngEdited(const QString& url, const QString& first, int endLength) const
    {
        QByteArray b = QByteArray::fromBase64(url.section(QLatin1Char(','), 1).toLatin1());
        const qsizetype end = b.lastIndexOf("IEND") - 4;
        b[end] = char(endLength >> 24);
        b[end + 1] = char(endLength >> 16);
        b[end + 2] = char(endLength >> 8);
        b[end + 3] = char(endLength);
        if (!first.isEmpty())
            b.insert(8, pngChunk(first.toLatin1().constData(), {}));
        return dataUrl(QStringLiteral("png"), b);
    }
    // One pixel of `color` under `tint` at `strength`, as the host shows it.
    Q_INVOKABLE QColor tintedPixel(const QColor& color, const QColor& tint, double strength) const
    {
        QImage image(1, 1, QImage::Format_RGB32);
        image.fill(color);
        return Logos::ThemePicture::tinted(image, tint, strength).pixelColor(0, 0);
    }
    // `color` in Display P3, as sRGB shows it.
    Q_INVOKABLE QColor fromDisplayP3(const QColor& color) const
    {
        return QColorSpace(QColorSpace::DisplayP3).transformationToColorSpace(QColorSpace::SRgb).map(color);
    }
    Q_INVOKABLE bool copyFile(const QString& from, const QString& to) const { return QFile::copy(from, to); }
    // A PNG that is only a header saying it is `width` × `height`, and no pixels.
    Q_INVOKABLE QString pngHeaderUrl(int width, int height) const
    {
        QByteArray ihdr;
        QDataStream(&ihdr, QIODevice::WriteOnly) << quint32(width) << quint32(height) << quint8(8)
                                                 << quint8(6) << quint8(0) << quint8(0) << quint8(0);
        return dataUrl(QStringLiteral("png"), QByteArray("\x89PNG\r\n\x1a\n", 8)
                                                  + pngChunk("IHDR", ihdr)
                                                  + pngChunk("IDAT", QByteArray::fromHex("789c030000000001"))
                                                  + pngChunk("IEND", {}));
    }
    // An 8 × 8 JPEG frame with `scans` empty scans, and `afterStart` (hex)
    // right after its start marker.
    Q_INVOKABLE QString jpegScansUrl(int scans, const QString& afterStart = QString()) const
    {
        QByteArray jpeg = QByteArray::fromHex("FFD8") + QByteArray::fromHex(afterStart.toLatin1())
                          + QByteArray::fromHex("FFC0000B080008000801011100");
        for (int i = 0; i < scans; ++i)
            jpeg += QByteArray::fromHex("FFDA000801010000" "3F0000");
        jpeg += QByteArray::fromHex("FFD9");
        return dataUrl(QStringLiteral("jpeg"), jpeg);
    }
    // A JPEG's markers up to its first scan ("E0", "DB", ...), from a file
    // or a data URL.
    Q_INVOKABLE QStringList jpegMarkers(const QString& pathOrUrl) const
    {
        const QByteArray b = pathOrUrl.startsWith(QLatin1String("data:"))
            ? QByteArray::fromBase64(pathOrUrl.section(QLatin1Char(','), 1).toLatin1())
            : readBytes(pathOrUrl);
        QStringList out;
        qsizetype i = 2;
        while (i + 4 <= b.size() && uchar(b.at(i)) == 0xFF) {
            const uchar marker = uchar(b.at(i + 1));
            out << QString::number(marker, 16).toUpper();
            if (marker == 0xDA || marker == 0xD9)
                break;
            i += 2 + ((uchar(b.at(i + 2)) << 8) | uchar(b.at(i + 3)));
        }
        return out;
    }
    // A stored picture as a JPEG decoder sees it.
    Q_INVOKABLE QVariantMap imageInfo(const QString& path) const
    {
        QImageReader reader(path, "jpeg");
        reader.setAutoDetectImageFormat(false);
        const QImage image = reader.read();
        return { { "ok", !image.isNull() }, { "width", image.width() }, { "height", image.height() },
                 { "top", image.isNull() ? QColor() : image.pixelColor(image.width() / 2, 0) },
                 { "bottom", image.isNull() ? QColor() : image.pixelColor(image.width() / 2, image.height() - 1) },
                 { "texts", image.textKeys() }, { "profile", image.colorSpace().isValid() } };
    }
    // The picture in a data URL, as a file; padded after its end to `padTo` bytes.
    Q_INVOKABLE bool writePicture(const QString& path, const QString& url, int padTo = 0) const
    {
        QFile f(path);
        QByteArray bytes = QByteArray::fromBase64(url.section(QLatin1Char(','), 1).toLatin1());
        if (bytes.size() < padTo)
            bytes.append(QByteArray(padTo - bytes.size(), '\0'));
        return f.open(QIODevice::WriteOnly | QIODevice::Truncate) && f.write(bytes) == bytes.size();
    }
    Q_INVOKABLE QString sha256Of(const QString& path) const
    {
        return QString::fromLatin1(QCryptographicHash::hash(readBytes(path), QCryptographicHash::Sha256).toHex());
    }
    Q_INVOKABLE QStringList entriesOf(const QString& dir) const
    {
        return QDir(dir).entryList(QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot,
                                   QDir::Name);
    }
    // What the host's image provider gives for `url` at `width` × `height`.
    Q_INVOKABLE QVariantMap providerImage(const QUrl& url, int width, int height) const
    {
        Logos::ThemePicture::Provider provider;
        QSize size;
        const QImage image = provider.requestImage(url.path().mid(1), &size, QSize(width, height));
        return { { "ok", !image.isNull() }, { "width", image.width() }, { "height", image.height() },
                 { "sourceWidth", size.width() }, { "sourceHeight", size.height() },
                 { "top", image.isNull() ? QColor() : image.pixelColor(image.width() / 2, 0) },
                 { "bottom", image.isNull() ? QColor() : image.pixelColor(image.width() / 2, image.height() - 1) },
                 // The same for copies of one image.
                 { "cacheKey", QString::number(image.cacheKey()) } };
    }
    // providerImage(), with another theme shown just as the provider has
    // found the picture, before it reads it.
    Q_INVOKABLE QVariantMap providerImageAcrossASwitch(const QUrl& url, int width, int height) const
    {
        Logos::ThemePicture::setFoundHookForTests([] {
            Logos::ThemePicture::keepOnly(QStringLiteral("dark"));
        });
        const QVariantMap result = providerImage(url, width, height);
        Logos::ThemePicture::setFoundHookForTests(nullptr);
        return result;
    }
    // image://recording/… in `item`'s engine, and the size it was last asked for.
    Q_INVOKABLE void addRecordingProvider(QObject* item) const
    {
        QQmlEngine* engine = qmlEngine(item);
        if (engine && !engine->imageProvider(QStringLiteral("recording")))
            engine->addImageProvider(QStringLiteral("recording"), new RecordingProvider);
    }
    Q_INVOKABLE QSize recordedSize() const { return RecordingProvider::lastAsked(); }
    Q_INVOKABLE QString environment(const QString& name) const
    {
        return qEnvironmentVariable(name.toUtf8().constData());
    }
    // How many images `count` views asking for `url` at once get, each on
    // its own thread with its own provider, as Qt asks. All start together,
    // so each would read for itself unless the later ones wait.
    Q_INVOKABLE int distinctImagesAtOnce(const QUrl& url, int width, int height, int count) const
    {
        std::vector<std::unique_ptr<Logos::ThemePicture::Provider>> providers;
        for (int i = 0; i < count; ++i)
            providers.push_back(std::make_unique<Logos::ThemePicture::Provider>());
        std::vector<qint64> keys(count, 0);
        std::vector<std::thread> threads;
        std::atomic<int> waiting(count);
        for (int i = 0; i < count; ++i)
            threads.emplace_back([&, i] {
                waiting.fetch_sub(1);
                while (waiting.load() > 0)
                    std::this_thread::yield();
                QSize size;
                keys[i] = providers[i]->requestImage(url.path().mid(1), &size, QSize(width, height)).cacheKey();
            });
        for (std::thread& t : threads)
            t.join();
        if (std::count(keys.begin(), keys.end(), 0) > 0)
            return 0;
        return int(QSet<qint64>(keys.begin(), keys.end()).size());
    }
    // An Image's status for `url` at `side` × `side` in an engine without the
    // picture provider, as an app's would be, while the host's engine shows
    // it with `hostCaches`: "host <status>, elsewhere <status>".
    Q_INVOKABLE QString statusElsewhere(const QUrl& url, bool hostCaches, int side) const
    {
        static const char* const names[] = { "null", "ready", "loading", "error" };
        const auto show = [&](QQmlEngine& engine, bool cache, std::unique_ptr<QObject>& image) {
            QQmlComponent c(&engine);
            c.setData(QStringLiteral("import QtQuick\nImage { sourceSize: Qt.size(%1, %1); cache: %2 }")
                          .arg(side).arg(cache ? "true" : "false").toUtf8(), QUrl());
            image.reset(c.create());
            if (!image)
                return QStringLiteral("not made");
            image->setProperty("source", url);
            QTest::qWaitFor([&] { return image->property("status").toInt() != 2; }, 5000);
            return QString::fromLatin1(names[image->property("status").toInt()]);
        };
        QQmlEngine host, app;
        Logos::ThemeManager::addPictureProvider(&host);
        std::unique_ptr<QObject> shown, asked;
        const QString seen = show(host, hostCaches, shown);
        return QStringLiteral("host %1, elsewhere %2").arg(seen, show(app, true, asked));
    }
    // A PNG with a colour profile `inflated` bytes long, saying so in its
    // header; its chunk padded with zeros to `chunkBytes` where that is more.
    Q_INVOKABLE QString pngWithProfile(const QString& url, int inflated, int chunkBytes) const
    {
        QByteArray profile;
        QDataStream(&profile, QIODevice::WriteOnly) << quint32(inflated);
        profile.append(QByteArray(inflated - 4, '\0'));
        QByteArray data = QByteArray("p\0\0", 3) + qCompress(profile).mid(4);
        if (data.size() < chunkBytes)
            data.append(QByteArray(chunkBytes - data.size(), '\0'));
        QByteArray b = QByteArray::fromBase64(url.section(QLatin1Char(','), 1).toLatin1());
        // After the header: 8 bytes of magic, 25 of IHDR.
        b.insert(33, pngChunk("iCCP", data));
        return dataUrl(QStringLiteral("png"), b);
    }
    // The picture in `url` written over `path` at the same size and time,
    // padded after its end: false if it can't be.
    Q_INVOKABLE bool replaceKeepingSizeAndTime(const QString& path, const QString& url) const
    {
        const QFileInfo before(path);
        QByteArray bytes = QByteArray::fromBase64(url.section(QLatin1Char(','), 1).toLatin1());
        if (bytes.size() > before.size())
            return false;
        bytes.append(QByteArray(before.size() - bytes.size(), '\0'));
        const QDateTime modified = before.lastModified();
        QFile f(path);
        if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate) || f.write(bytes) != bytes.size() || !f.flush())
            return false;
        if (!f.setFileTime(modified, QFileDevice::FileModificationTime))
            return false;
        f.close();
        const QFileInfo after(path);
        return after.size() == before.size() && after.lastModified() == modified;
    }
    // What a theme's styles change, for a document as parse() reads it.
    Q_INVOKABLE QVariantMap componentsOf(const QString& json) const
    {
        return Logos::ThemeStore::componentsOf(parse(json).value("theme").toMap());
    }
    // A theme's icons (ThemeIcons): `svg` as kept for `name`, or why not.
    Q_INVOKABLE QVariantMap iconSanitized(const QString& svg, const QString& name) const
    {
        QString problem;
        QStringList ignored;
        const QByteArray out = Logos::ThemeIcons::sanitized(svg, name, &problem, &ignored);
        return { { "ok", !out.isEmpty() }, { "svg", QString::fromUtf8(out) }, { "problem", problem },
                 { "ignored", ignored }, { "draws", !out.isEmpty() && Logos::ThemeIcons::drawsSomething(out) } };
    }
    Q_INVOKABLE QStringList iconNames() const { return Logos::ThemeIcons::names(); }
    Q_INVOKABLE QStringList fixedIconNames() const { return Logos::ThemeIcons::fixedNames(); }
    Q_INVOKABLE QColor iconColour(const QString& name) const { return Logos::ThemeIcons::colourOf(name); }
    Q_INVOKABLE QSizeF iconSize(const QString& name) const { return Logos::ThemeIcons::sizeOf(name); }
    // A shipped icon's file's own width and height.
    Q_INVOKABLE QSizeF iconFileSize(const QUrl& url) const
    {
        QFile f(QLatin1Char(':') + url.path());
        if (!f.open(QIODevice::ReadOnly))
            return {};
        static const QRegularExpression tag(QStringLiteral("<svg[^>]*>"));
        static const QRegularExpression width(QStringLiteral("\\swidth=\"([0-9.]+)\""));
        static const QRegularExpression height(QStringLiteral("\\sheight=\"([0-9.]+)\""));
        const QString svg = tag.match(QString::fromUtf8(f.readAll())).captured(0);
        return { width.match(svg).captured(1).toDouble(), height.match(svg).captured(1).toDouble() };
    }
    // The paints of a shipped icon's file other than "none".
    Q_INVOKABLE QStringList iconFilePaints(const QUrl& url) const
    {
        QFile f(QLatin1Char(':') + url.path());
        if (!f.open(QIODevice::ReadOnly))
            return {};
        static const QRegularExpression paint(QStringLiteral("(?:fill|stroke)=\"([^\"]+)\""));
        QStringList out;
        for (auto it = paint.globalMatch(QString::fromUtf8(f.readAll())); it.hasNext();) {
            const QString v = it.next().captured(1);
            const QString colour = QColor(v).isValid() ? QColor(v).name() : v;
            if (v != QLatin1String("none") && !out.contains(colour))
                out << colour;
        }
        return out;
    }
    // What image://logos-icons/<key> draws at `width` × `height`.
    Q_INVOKABLE QVariantMap iconImage(const QUrl& url, int width, int height) const
    {
        Logos::ThemeIcons::Provider provider;
        QSize size;
        const QImage image = provider.requestImage(url.path().mid(1), &size, QSize(width, height));
        int shown = 0;
        QColor colour;
        for (int y = 0; y < image.height(); ++y)
            for (int x = 0; x < image.width(); ++x) {
                const QColor c = image.pixelColor(x, y);
                if (c.alpha() == 255 && !colour.isValid())
                    colour = c;
                if (c.alpha() >= 64)
                    ++shown;
            }
        return { { "ok", !image.isNull() }, { "width", image.width() }, { "height", image.height() },
                 { "sourceWidth", size.width() }, { "sourceHeight", size.height() },
                 { "shown", shown }, { "colour", colour } };
    }
    // An Image in a fresh engine, as an app's view has its own: `source` is a
    // QML expression, with Logos.Icons imported when `usesIcons`. Uncached, as
    // engines share Qt's image cache: only this engine's provider can draw it.
    // Its status once loaded or failed, the URL it shows and its width.
    Q_INVOKABLE QVariantMap imageInAnotherEngine(const QString& source, bool usesIcons, int side) const
    {
        static const char* const names[] = { "null", "ready", "loading", "error" };
        QQmlEngine engine;
        QQmlComponent c(&engine);
        c.setData(QStringLiteral("import QtQuick\n%1Image { cache: false; sourceSize: Qt.size(%2, %2); source: %3 }")
                      .arg(usesIcons ? QStringLiteral("import Logos.Icons\n") : QString())
                      .arg(side)
                      .arg(source)
                      .toUtf8(),
                  QUrl());
        std::unique_ptr<QObject> image(c.create());
        if (!image)
            return { { "status", c.errorString() } };
        (void)QTest::qWaitFor([&] { return image->property("status").toInt() != 2; }, 5000);
        return { { "status", QString::fromLatin1(names[image->property("status").toInt()]) },
                 { "source", image->property("source").toUrl().toString() },
                 { "width", image->property("implicitWidth") } };
    }
    Q_INVOKABLE QVariantList componentDefaults() const { return Logos::ThemeStore::componentDefaults(); }
    Q_INVOKABLE QStringList componentTableProblems() const { return Logos::ThemeStore::componentTableProblems(); }
    // "kind.variant.key" for each d.style() call in ControlTokens.qml, as
    // built into the library; empty if it can't be read.
    Q_INVOKABLE QStringList styleCalls() const
    {
        QFile f(QStringLiteral(":/qt/qml/Logos/Theme/ControlTokens.qml"));
        if (!f.open(QIODevice::ReadOnly))
            return {};
        static const QRegularExpression call(
            QStringLiteral(R"re(d\.style\("(\w+)",\s*"(\w*)",\s*"(\w+)")re"));
        QStringList out;
        for (auto it = call.globalMatch(QString::fromUtf8(f.readAll())); it.hasNext();) {
            const auto m = it.next();
            out << m.captured(1) + QLatin1Char('.') + m.captured(2) + QLatin1Char('.') + m.captured(3);
        }
        return out;
    }
    Q_INVOKABLE QStringList paletteTokens() const { return Logos::ThemeStore::paletteTokens(); }
    Q_INVOKABLE QStringList metricTokens() const { return Logos::ThemeStore::metricTokens(); }
    Q_INVOKABLE int metric(const QString& token) const { return Logos::ThemeStore::metric(token); }
    Q_INVOKABLE QString savedTheme() const
    {
        return QSettings(m_installDir + "/theme.ini", QSettings::IniFormat).value("theme").toString();
    }
    Q_INVOKABLE QString savedDensity() const
    {
        return QSettings(m_installDir + "/theme.ini", QSettings::IniFormat).value("density").toString();
    }
    // As if a hand-edited theme.ini held `value`, re-read from disk.
    Q_INVOKABLE void reloadWithSavedDensity(const QString& value) const
    {
        const QString file = m_installDir + "/theme.ini";
        {
            QSettings settings(file, QSettings::IniFormat);
            settings.setValue("density", value);
        }
        Logos::ThemeStore::instance()->setChoiceFile(QString());
        Logos::ThemeStore::instance()->setChoiceFile(file);
    }
    Q_INVOKABLE bool storeIsRegistered() const
    {
        return qApp->property("_logos_theme_store").value<QObject*>()
               == Logos::ThemeStore::instance();
    }
    // The colour a host painting in C++ gets.
    Q_INVOKABLE QColor storeColor(const QString& token) const
    {
        return Logos::ThemeStore::instance()->color(token);
    }
    // ThemeStore::brush() for a w × h area at (x, y), with red as the fallback.
    Q_INVOKABLE QVariantMap storeBrush(const QString& slot, qreal x, qreal y, qreal w, qreal h) const
    {
        const QBrush b = Logos::ThemeStore::instance()->brush(slot, QRectF(x, y, w, h), Qt::red);
        const QGradient* g = b.gradient();
        if (!g)
            return { { "solid", b.color() } };
        QVariantMap out{ { "stops", int(g->stops().size()) }, { "first", g->stops().first().second } };
        if (g->type() == QGradient::LinearGradient) {
            const auto* l = static_cast<const QLinearGradient*>(g);
            out.insert("type", "linear");
            out.insert("start", l->start());
            out.insert("end", l->finalStop());
        } else {
            const auto* r = static_cast<const QRadialGradient*>(g);
            out.insert("type", "radial");
            out.insert("center", r->center());
            out.insert("radius", r->radius());
        }
        return out;
    }
    // The colour at (x, y) of a w × h image, green, painted with
    // ThemeStore::brush() for the whole of it, as a C++ host would. Green
    // shows wherever the brush lets through what is under it.
    Q_INVOKABLE QColor storeBrushPixel(const QString& slot, int w, int h, int x, int y) const
    {
        QImage image(w, h, QImage::Format_ARGB32_Premultiplied);
        image.fill(Qt::green);
        QPainter painter(&image);
        painter.fillRect(QRectF(0, 0, w, h), Logos::ThemeStore::instance()->brush(slot, QRectF(0, 0, w, h), Qt::red));
        painter.end();
        return image.pixelColor(x, y);
    }
    Q_INVOKABLE void placeView(QQuickItem* viewRoot, qreal x, qreal y, qreal windowWidth,
                               qreal windowHeight) const
    {
        Logos::ThemeManager::placeView(viewRoot, QPointF(x, y), QSizeF(windowWidth, windowHeight));
    }
    Q_INVOKABLE bool appSettingsHaveTheme() const
    {
        return !QSettings().allKeys().filter("theme", Qt::CaseInsensitive).isEmpty();
    }

    // `property` of Theme as seen from a second, independent QQmlEngine, the
    // way Basecamp has one engine per view.
    Q_INVOKABLE QVariant fromOtherEngine(const QString& property)
    {
        if (!m_otherView) {
            m_otherEngine = new QQmlEngine;
            QQmlComponent c(m_otherEngine);
            c.setData("import QtQuick\nimport Logos.Theme\nQtObject {\n"
                      "    property string current: Theme.currentTheme\n"
                      "    property color background: Theme.palette.background\n"
                      "    property string density: Theme.density\n"
                      "    property int buttonHeight: Theme.controls.button.height\n}\n",
                      QUrl());
            m_otherView = c.create();
            if (!m_otherView)
                qWarning() << c.errors();
        }
        return m_otherView ? m_otherView->property(property.toUtf8()) : QVariant();
    }

    // Theme.viewClass in a fresh engine whose root item ThemeManager follows,
    // with the root `first` then `second` wide, as Basecamp does per view.
    Q_INVOKABLE QStringList viewClassesFollowing(qreal first, qreal second) const
    {
        QQmlEngine engine;
        QQmlComponent c(&engine);
        c.setData("import QtQuick\nimport Logos.Theme\n"
                  "Item { property string viewClass: Theme.viewClass }\n", QUrl());
        std::unique_ptr<QObject> object(c.create());
        auto* root = qobject_cast<QQuickItem*>(object.get());
        if (!root)
            return {};
        root->setWidth(first);
        Logos::ThemeManager::followViewWidth(root);
        QStringList seen { root->property("viewClass").toString() };
        root->setWidth(second);
        seen << root->property("viewClass").toString();
        return seen;
    }

    // Must run before the app goes away; this helper is static.
    Q_INVOKABLE void closeOtherEngine()
    {
        delete m_otherView;
        m_otherView = nullptr;
        delete m_otherEngine;
        m_otherEngine = nullptr;
    }

private:
    static QString encoded(const QString& format, const QImage& image)
    {
        QByteArray bytes;
        QBuffer buffer(&bytes);
        buffer.open(QIODevice::WriteOnly);
        QImageWriter(&buffer, format.toLatin1()).write(image);
        return dataUrl(format, bytes);
    }
    static QString dataUrl(const QString& format, const QByteArray& bytes)
    {
        return QStringLiteral("data:image/%1;base64,").arg(format) + QString::fromLatin1(bytes.toBase64());
    }
    static QByteArray pngChunk(const char* type, const QByteArray& data)
    {
        QByteArray body = QByteArray(type) + data;
        quint32 crc = 0xFFFFFFFF;
        for (const char c : std::as_const(body)) {
            crc ^= uchar(c);
            for (int k = 0; k < 8; ++k)
                crc = (crc >> 1) ^ (0xEDB88320 & (0u - (crc & 1)));
        }
        QByteArray out;
        QDataStream(&out, QIODevice::WriteOnly) << quint32(data.size());
        out += body;
        QByteArray tail;
        QDataStream(&tail, QIODevice::WriteOnly) << quint32(~crc);
        return out + tail;
    }
    static QByteArray readBytes(const QString& path)
    {
        QFile f(path);
        return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
    }

    QString m_installDir;
    QTemporaryDir m_outside;
    QQmlEngine* m_otherEngine = nullptr;
    QObject* m_otherView = nullptr;
};

// First existing directory from `candidates`, else empty.
static QString firstExisting(const QStringList& candidates)
{
    for (const QString& p : candidates) {
        if (!p.isEmpty() && QDir(p).exists())
            return p;
    }
    return {};
}

int main(int argc, char* argv[])
{
    // Required by `Settings` (used in Theme.qml) — must be set before any
    // QGuiApplication / QQmlEngine is constructed.
    QCoreApplication::setOrganizationName("Logos");
    QCoreApplication::setOrganizationDomain("logos.co");
    QCoreApplication::setApplicationName("LogosDesignSystemTests");
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope,
                       QStandardPaths::writableLocation(QStandardPaths::TempLocation));
    QSettings::setDefaultFormat(QSettings::IniFormat);

    QQuickStyle::setStyle("Basic");

    // Logos.Theme/.Controls/.Icons are STATIC-linked via logos_design_system
    // and register into the process qrc at load time, so tst_*.qml files can
    // `import Logos.*` without the engine needing an addImportPath call.

    // Resolve where tst_*.qml files live, in priority order:
    //   1. QUICK_TEST_SOURCE_DIR env var (manual override)
    //   2. compile-time path (set by CMake; valid during in-tree build & ctest)
    //   3. install layout (set by the flake's installPhase; valid post-install)
    const QString binDir = QFileInfo(
        QString::fromUtf8(argv[0])).absolutePath();
    const QString sourceDir = firstExisting({
        qEnvironmentVariable("QUICK_TEST_SOURCE_DIR"),
        QString::fromUtf8(QUICK_TEST_SOURCE_DIR),
        binDir + "/../share/logos-design-system-tests",
    });

    // tst_ThemeRegistry: themes from tests/fixtures/themes, installs into a
    // throwaway directory. The broken fixtures' warnings are muted.
    QLoggingCategory::setFilterRules(QStringLiteral("logos.theme.warning=false"));
    static QTemporaryDir installDir;
    Logos::ThemeStore::instance()->addDirectory(sourceDir + "/fixtures/themes");
    // As a host bundles its own themes: in Qt resources.
    Logos::ThemeStore::instance()->addDirectory(QStringLiteral(":/themes"));
    static Logos::ThemeManager themeManager(installDir.path());
    static ThemeTestHelper themeTestHelper(installDir.path());
    qmlRegisterSingletonInstance("LogosTests", 1, 0, "ThemeManager", &themeManager);
    qmlRegisterSingletonInstance("LogosTests", 1, 0, "ThemeTestHelper", &themeTestHelper);
    static Resources resources;
    qmlRegisterSingletonInstance("LogosTests", 1, 0, "Resources", &resources);
    static HeldKey heldKey;
    qmlRegisterSingletonInstance("LogosTests", 1, 0, "HeldKey", &heldKey);

    const QByteArray sourceDirBytes = sourceDir.toUtf8();
    const char* sourceDirPtr = sourceDirBytes.isEmpty()
        ? nullptr : sourceDirBytes.constData();

    return quick_test_main(
        argc, argv, "LogosDesignSystemTests", sourceDirPtr);
}

#include "main.moc"
