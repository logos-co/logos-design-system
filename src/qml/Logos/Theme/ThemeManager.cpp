#include "ThemeManager.h"
#include "ThemeFiles.h"
#include "ThemeStore.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>

namespace {
// In the themes directory, beside the themes.
const QString kChoiceFile = QStringLiteral("theme.ini");
}

Logos::ThemeManager::ThemeManager(const QString& dir, QObject* parent)
    : QObject(parent)
    , m_dir(QDir::isAbsolutePath(dir) ? QDir::cleanPath(dir) : QString())
{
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
}

QVariantMap Logos::ThemeManager::read(const QUrl& file, QByteArray* data) const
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
    *data = ThemeFiles::read(path, ThemeStore::maxDocumentBytes, true, &problem);
    if (problem == ThemeFiles::Problem::NotRegular)
        return fail(tr("Not a file: %1").arg(path));
    if (problem != ThemeFiles::Problem::None)
        return fail(tr("Can't read %1").arg(path));
    if (data->size() > ThemeStore::maxDocumentBytes)
        return fail(tr("The file is larger than 64 KiB."));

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

    if (m_dir.isEmpty())
        return fail(tr("No themes directory."));
    // Its folder would sit where the choice is saved, or where QSettings
    // locks it (theme.ini.lock), which would hang every later save.
    if (id == kChoiceFile || id.startsWith(kChoiceFile + QLatin1Char('.')))
        return fail(tr("The id \u201c%1\u201d is reserved.").arg(id));
    // A copy in another directory would keep being shown instead of this one.
    auto* store = ThemeStore::instance();
    const QString owner = store->directoryOf(id);
    if (!owner.isEmpty() && owner != m_dir)
        return fail(tr("Another theme folder already provides the id \u201c%1\u201d.").arg(id));
    QString replaces;
    if (owner == m_dir)
        for (const QVariant& t : store->themes())
            if (t.toMap().value("id").toString() == id)
                replaces = t.toMap().value("name").toString();
    out.insert("replaces", replaces);
    out.insert("ok", true);
    return out;
}

QVariantMap Logos::ThemeManager::check(const QUrl& file) const
{
    QByteArray data;
    return read(file, &data);
}

QVariantMap Logos::ThemeManager::install(const QUrl& file, const QString& replacing) const
{
    QByteArray data;
    QVariantMap out = read(file, &data);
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
    if (!replaces.isEmpty() && replacing != id)
        return fail(tr("\u201c%1\u201d is already installed.").arg(replaces));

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

bool Logos::ThemeManager::select(const QString& id) const
{
    return ThemeStore::instance()->setCurrent(id);
}

bool Logos::ThemeManager::setDensity(const QString& density) const
{
    return ThemeStore::instance()->setDensity(density);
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

    if (store->current() == id)
        store->setCurrent(QStringLiteral("dark"));
    store->rescan();
    out.insert("ok", true);
    return out;
}
