#include "ThemeManager.h"
#include "ThemeFiles.h"
#include "ThemePicture.h"
#include "ThemeStore.h"

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QFileInfo>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>

#include <algorithm>
#include <utility>

namespace {
// In the themes directory, beside the themes.
const QString kChoiceFile = QStringLiteral("theme.ini");

// The longest string in `json` with its quotes, found without parsing it.
qsizetype longestString(const QByteArray& json)
{
    qsizetype longest = 0, start = -1;
    for (qsizetype i = 0; i < json.size(); ++i) {
        const char c = json.at(i);
        if (start < 0) {
            if (c == '"')
                start = i;
        } else if (c == '\\') {
            ++i;
        } else if (c == '"') {
            longest = std::max(longest, i + 1 - start);
            start = -1;
        }
    }
    return longest;
}
}

Logos::ThemeManager::ThemeManager(const QString& dir, QObject* parent)
    : QObject(parent)
    , m_dir(QDir::isAbsolutePath(dir) ? QDir::cleanPath(dir) : QString())
{
    m_pool.setMaxThreadCount(1);
    if (m_dir.isEmpty())
        qWarning("ThemeManager: themes directory must be absolute: %s", qPrintable(dir));
    else {
        // Exists before anything is saved in it.
        QDir().mkpath(m_dir);
        ThemeFiles::removeLeftovers(m_dir);
        ThemeStore::instance()->setChoiceFile(m_dir + QLatin1Char('/') + kChoiceFile);
        ThemeStore::instance()->addDirectory(m_dir);
    }
    connect(ThemeStore::instance(), &ThemeStore::densityChoiceChanged,
            this, &ThemeManager::densityChoiceChanged);
    connect(ThemeStore::instance(), &ThemeStore::currentChanged, this, &ThemeManager::pictureChanged);
    connect(ThemeStore::instance(), &ThemeStore::savedChanged, this, &ThemeManager::savedChanged);
    connect(ThemeStore::instance(), &ThemeStore::themesChanged, this, &ThemeManager::pictureChanged);
}

Logos::ThemeManager::~ThemeManager()
{
    // A check under way finishes; one not started yet is dropped.
    m_pool.clear();
    m_pool.waitForDone();
}

QVariantMap Logos::ThemeManager::read(const QUrl& file, QByteArray* data, QByteArray* picture) const
{
    return settle(prepare(file, m_dir, data, picture));
}

// Everything but what the store knows, so on any thread.
QVariantMap Logos::ThemeManager::prepare(const QUrl& file, const QString& dir, QByteArray* data,
                                         QByteArray* picture)
{
    QVariantMap out{ { "ok", false }, { "id", QString() }, { "name", QString() },
                     { "author", QString() }, { "replaces", QString() },
                     { "errors", QStringList{} }, { "warnings", QStringList{} } };
    auto fail = [&](const QString& why) {
        out.insert("errors", QStringList{ why });
        return out;
    };

    if (!file.isLocalFile())
        return fail(tr("Choose a file on this computer."));
    const QString path = file.toLocalFile();
    ThemeFiles::Problem problem;
    // At most one byte past the limit.
    *data = ThemeFiles::read(path, ThemePicture::maxSharedBytes, true, &problem);
    if (problem == ThemeFiles::Problem::NotRegular)
        return fail(tr("Not a file: %1").arg(path));
    if (problem != ThemeFiles::Problem::None)
        return fail(tr("Can't read %1").arg(path));
    if (data->size() > ThemePicture::maxSharedBytes)
        return fail(tr("The file is larger than 6 MiB."));
    // Only one string, the picture, may be large: anything else is refused
    // before it is parsed.
    if (data->size() > ThemeStore::maxDocumentBytes
        && data->size() - longestString(*data) > ThemeStore::maxDocumentBytes)
        return fail(tr("The theme is larger than 64 KiB without its picture."));

    const QVariantMap parsed = ThemeStore::parseDocument(*data, ThemeStore::Validation::Strict);
    out.insert("warnings", parsed.value("warnings"));
    if (!parsed.value("ok").toBool()) {
        out.insert("errors", parsed.value("errors"));
        return out;
    }
    const QVariantMap theme = parsed.value("theme").toMap();
    const QString id = theme.value("id").toString();   // validated: [a-z0-9_.-] only
    out.insert("id", id);
    out.insert("name", theme.value("name"));
    out.insert("author", theme.value("author"));

    if (dir.isEmpty())
        return fail(tr("No themes directory."));
    // Its folder would sit where the choice is saved, or where QSettings
    // locks it (theme.ini.lock), which would hang every later save.
    if (id == kChoiceFile || id.startsWith(kChoiceFile + QLatin1Char('.')))
        return fail(tr("The id \u201c%1\u201d is reserved.").arg(id));

    // The picture is decoded once, here, and kept as its pixels alone; the
    // file installed names it instead of carrying it.
    const QVariantMap shown = theme.value("pictures").toMap().value("background").toMap();
    QJsonObject pictures;
    if (!shown.isEmpty()) {
        QString why;
        QImage image = ThemePicture::decode(shown.value("bytes").toByteArray(),
                                            shown.value("format").toByteArray(), {}, &why);
        if (image.isNull())
            return fail(QStringLiteral("'pictures.background.image' %1").arg(why));
        const QVariantMap palette = theme.value("palette").toMap();
        // Measured as it will show: opaque, in sRGB.
        const QImage flat = ThemePicture::flattened(std::move(image), ThemeStore::pictureTint(palette));
        const QColor tint = shown.value("tint").value<QColor>();
        const double asked = shown.value("tintStrength").toDouble();
        const double strength = ThemeStore::pictureTintStrength(flat, theme, tint, asked);
        if (strength > asked)
            out.insert("warnings", ThemeStore::withFirst(out.value("warnings").toStringList(), QStringLiteral(
                "'pictures.background.tintStrength' raised from %1 to %2, so text reads on the picture")
                .arg(asked).arg(strength)));
        // check() leaves the encoding to install(); the hash is as long.
        QByteArray sha256(64, '0');
        if (picture) {
            *picture = ThemePicture::toJpeg(flat);
            if (picture->isEmpty())
                return fail(tr("The picture doesn't fit in 8 MiB."));
            sha256 = QCryptographicHash::hash(*picture, QCryptographicHash::Sha256).toHex();
        }
        QJsonObject background{
            { "image", ThemePicture::fileName }, { "fit", QStringLiteral("cover") },
            { "tintStrength", strength }, { "sha256", QString::fromLatin1(sha256) },
        };
        if (tint.isValid())
            background.insert("tint", tint.name().toUpper());
        pictures.insert("background", background);
    }
    // Only what was read: no other slot or key comes along.
    QJsonObject doc = QJsonDocument::fromJson(*data).object();
    const bool rewrite = doc.contains("pictures") || doc.contains("icons");
    if (doc.contains("pictures")) {
        if (pictures.isEmpty())
            doc.remove("pictures");
        else
            doc.insert("pictures", pictures);
    }
    // Each icon as written again, not as shared.
    if (doc.contains("icons")) {
        const QVariantMap read = theme.value("icons").toMap();
        QJsonObject icons;
        for (auto it = read.cbegin(); it != read.cend(); ++it)
            icons.insert(it.key(), QString::fromUtf8(it.value().toByteArray()));
        if (icons.isEmpty())
            doc.remove("icons");
        else
            doc.insert("icons", icons);
    }
    if (rewrite)
        *data = QJsonDocument(doc).toJson(QJsonDocument::Compact);
    if (data->size() > ThemeStore::maxDocumentBytes)
        return fail(doc.contains("icons") ? tr("The theme is larger than 64 KiB once its icons are written again.")
                    : shown.isEmpty()     ? tr("The file is larger than 64 KiB.")
                                          : tr("The theme is larger than 64 KiB without its picture."));
    out.insert("ok", true);
    return out;
}

// What the store knows, so on the GUI thread, again at each use.
QVariantMap Logos::ThemeManager::settle(QVariantMap out) const
{
    if (!out.value("ok").toBool())
        return out;
    const QString id = out.value("id").toString();
    // A copy in another directory would keep being shown instead of this one.
    auto* store = ThemeStore::instance();
    const QString owner = store->directoryOf(id);
    if (!owner.isEmpty() && owner != m_dir) {
        out.insert("ok", false);
        out.insert("errors", QStringList{
            tr("Another theme folder already provides the id \u201c%1\u201d.").arg(id) });
        return out;
    }
    QString replaces;
    if (owner == m_dir)
        for (const QVariant& t : store->themes())
            if (t.toMap().value("id").toString() == id)
                replaces = t.toMap().value("name").toString();
    out.insert("replaces", replaces);
    return out;
}

void Logos::ThemeManager::startCheck(const QUrl& file)
{
    const int check = ++m_checks;
    m_checked = {};
    // A check asked for earlier and not started isn't wanted now.
    m_pool.clear();
    const QString dir = m_dir;
    m_pool.start([this, file, dir, check] {
        Checked done;
        done.file = file;
        // Before it is read: a change while it is read shows.
        const QFileInfo before(file.toLocalFile());
        done.size = before.size();
        done.modified = before.lastModified();
        done.prepared = prepare(file, dir, &done.data, &done.picture);
        QMetaObject::invokeMethod(this, [this, check, done] {
            if (check != m_checks)
                return;
            if (done.prepared.value("ok").toBool())
                m_checked = done;
            emit checked(done.file, settle(done.prepared));
        }, Qt::QueuedConnection);
    });
}

QVariantMap Logos::ThemeManager::check(const QUrl& file) const
{
    QByteArray data;
    return read(file, &data, nullptr);
}

QVariantMap Logos::ThemeManager::install(const QUrl& file, const QString& replacing) const
{
    QByteArray data, picture;
    QVariantMap out;
    // This file's check, if startCheck() kept one: what it read is written if
    // the file is unchanged since, else the file is read again.
    Checked kept;
    if (!m_checked.file.isEmpty() && m_checked.file == file)
        kept = std::exchange(m_checked, Checked{});
    const QFileInfo now(file.toLocalFile());
    const bool checked = !kept.file.isEmpty() && now.size() == kept.size
        && now.lastModified() == kept.modified;
    if (checked) {
        data = kept.data;
        picture = kept.picture;
        out = settle(kept.prepared);
    } else {
        out = read(file, &data, &picture);
    }
    const QString replaces = out.take("replaces").toString();
    out.remove("author");
    if (!out.value("ok").toBool())
        return out;
    auto fail = [&](const QString& why) {
        out.insert("ok", false);
        out.insert("errors", QStringList{ why });
        return out;
    };
    const QString id = out.value("id").toString();
    if (!replaces.isEmpty() && replacing != id) {
        // Kept for the install that replaces it, once the user agrees.
        if (checked)
            m_checked = kept;
        return fail(tr("\u201c%1\u201d is already installed.").arg(replaces));
    }

    // Built beside the others under a hidden name, then renamed into place,
    // so the folder holds only what was written here: the bytes validated,
    // never the source read again.
    const QString building = ThemeFiles::hiddenName(m_dir, ThemeFiles::installingPrefix);
    QFile outFile(building + QStringLiteral("/theme.json"));
    // On disk before the swap, so a power cut can't leave it empty.
    if (!QDir().mkdir(building) || !outFile.open(QIODevice::WriteOnly | QIODevice::NewOnly)
        || outFile.write(data) != data.size() || !outFile.flush() || !ThemeFiles::sync(outFile)) {
        outFile.close();
        ThemeFiles::remove(building);
        return fail(tr("Can't write %1").arg(outFile.fileName()));
    }
    outFile.close();
    if (!picture.isEmpty()) {
        QFile pictureFile(building + QLatin1Char('/') + ThemePicture::fileName);
        if (!pictureFile.open(QIODevice::WriteOnly | QIODevice::NewOnly)
            || pictureFile.write(picture) != picture.size() || !pictureFile.flush()
            || !ThemeFiles::sync(pictureFile)) {
            pictureFile.close();
            ThemeFiles::remove(building);
            return fail(tr("Can't write %1").arg(pictureFile.fileName()));
        }
        pictureFile.close();
    }

    const QString target = m_dir + QLatin1Char('/') + id;
    const QFileInfo existing(target);
    QString old;
    if (ThemeFiles::isLink(existing) || (existing.exists() && !existing.isDir())) {
        ThemeFiles::remove(building);
        return fail(tr("Can't replace %1").arg(target));
    }
    if (existing.exists()) {
        // Put back at start if the new one doesn't get in.
        old = ThemeFiles::replacedName(m_dir, id);
        if (!QDir().rename(target, old)) {
            ThemeFiles::remove(building);
            return fail(tr("Can't replace %1").arg(target));
        }
    }
    if (!QDir().rename(building, target)) {
        if (!old.isEmpty() && !QDir().rename(old, target))
            qWarning("ThemeManager: couldn't put %s back", qPrintable(target));
        ThemeFiles::remove(building);
        return fail(tr("Can't write %1").arg(target));
    }
    // Deleted where it lies if it can't be renamed, so a start can't put it
    // back after the user removes the new one.
    if (!old.isEmpty() && !ThemeFiles::remove(old))
        ThemeFiles::removeHidden(old);

    ThemeStore::instance()->addDirectory(m_dir);
    return out;
}

QUrl Logos::ThemeManager::pictureOf(const QString& id) const
{
    ThemePicture::Info info;
    if (!ThemePicture::lookup(id, &info))
        return {};
    return QUrl(QStringLiteral("image://%1/%2/%3")
                    .arg(QLatin1String(ThemePicture::providerName), id, info.key));
}

QUrl Logos::ThemeManager::picture() const
{
    return pictureOf(ThemeStore::instance()->current());
}

void Logos::ThemeManager::addPictureProvider(QQmlEngine* engine)
{
    engine->addImageProvider(QLatin1String(ThemePicture::providerName), new ThemePicture::Provider);
}

bool Logos::ThemeManager::select(const QString& id) const
{
    return ThemeStore::instance()->setCurrent(id);
}

bool Logos::ThemeManager::preview(const QString& id) const
{
    return ThemeStore::instance()->preview(id);
}

void Logos::ThemeManager::endPreview() const
{
    ThemeStore::instance()->endPreview();
}

bool Logos::ThemeManager::setDensity(const QString& density) const
{
    return ThemeStore::instance()->setDensity(density);
}

QString Logos::ThemeManager::saved() const
{
    return ThemeStore::instance()->saved();
}

QString Logos::ThemeManager::densityChoice() const
{
    return ThemeStore::instance()->densityChoice();
}

QString Logos::ThemeManager::defaultDensity() const
{
    return ThemeStore::defaultDensity();
}

void Logos::ThemeManager::followViewWidth(QQuickItem* viewRoot)
{
    QQmlEngine* engine = viewRoot ? qmlEngine(viewRoot) : nullptr;
    QObject* theme = engine ? engine->singletonInstance<QObject*>("Logos.Theme", "Theme") : nullptr;
    if (!theme) {
        qWarning("ThemeManager::followViewWidth: no Logos.Theme in the view's engine");
        return;
    }
    const auto apply = [viewRoot, theme] { theme->setProperty("viewWidth", viewRoot->width()); };
    QObject::connect(viewRoot, &QQuickItem::widthChanged, theme, apply);
    apply();

#if QT_VERSION >= QT_VERSION_CHECK(6, 9, 0)
    const auto applySafeArea = [viewRoot, theme] {
        const QMargins margins = viewRoot->window() ? viewRoot->window()->safeAreaMargins() : QMargins();
        theme->setProperty("safeAreaTop", margins.top());
        theme->setProperty("safeAreaBottom", margins.bottom());
    };
    const auto followWindow = [theme, applySafeArea](QQuickWindow* window) {
        if (window)
            QObject::connect(window, &QWindow::safeAreaMarginsChanged, theme, applySafeArea);
        applySafeArea();
    };
    QObject::connect(viewRoot, &QQuickItem::windowChanged, theme, followWindow);
    followWindow(viewRoot->window());
#endif
}

void Logos::ThemeManager::placeView(QQuickItem* viewRoot, const QPointF& offset,
                                    const QSizeF& windowSize)
{
    QQmlEngine* engine = viewRoot ? qmlEngine(viewRoot) : nullptr;
    QObject* theme = engine ? engine->singletonInstance<QObject*>("Logos.Theme", "Theme") : nullptr;
    if (!theme) {
        qWarning("ThemeManager::placeView: no Logos.Theme in the view's engine");
        return;
    }
    theme->setProperty("windowOffset", offset);
    theme->setProperty("windowSize", windowSize);
}

QVariantMap Logos::ThemeManager::remove(const QString& id) const
{
    QVariantMap out{ { "ok", false }, { "id", id }, { "errors", QStringList{} } };
    auto fail = [&](const QString& why) {
        out.insert("errors", QStringList{ why });
        return out;
    };

    auto* store = ThemeStore::instance();
    QString name;
    for (const QVariant& t : store->themes())
        if (t.toMap().value("id").toString() == id)
            name = t.toMap().value("name").toString();
    if (name.isEmpty())
        return fail(tr("There is no installed theme \u201c%1\u201d.").arg(id));
    out.insert("name", name);
    // Ids are validated as [a-z0-9_.-], so this stays inside m_dir.
    if (m_dir.isEmpty() || store->directoryOf(id) != m_dir)
        return fail(tr("\u201c%1\u201d is built in and can't be removed.").arg(name));

    // Renamed aside first, so a link swapped in after the check is deleted,
    // not followed.
    const QString dir = m_dir + QLatin1Char('/') + id;
    if (ThemeFiles::isLink(QFileInfo(dir)) || !ThemeFiles::remove(dir))
        return fail(tr("Can't remove %1").arg(dir));

    // The saved choice goes back to Dark; a preview of it just ends (rescan).
    if (store->saved() == id)
        store->setCurrent(QStringLiteral("dark"));
    store->rescan();
    out.insert("ok", true);
    return out;
}
