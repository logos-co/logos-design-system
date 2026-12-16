#include <QtQuickTest>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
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
#include <QQmlEngine>
#include <ThemeFiles.h>
#include <ThemeManager.h>
#include <ThemeStore.h>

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
    // What a theme's styles change, for a document as parse() reads it.
    Q_INVOKABLE QVariantMap componentsOf(const QString& json) const
    {
        return Logos::ThemeStore::componentsOf(parse(json).value("theme").toMap());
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
    static Logos::ThemeManager themeManager(installDir.path());
    static ThemeTestHelper themeTestHelper(installDir.path());
    qmlRegisterSingletonInstance("LogosTests", 1, 0, "ThemeManager", &themeManager);
    qmlRegisterSingletonInstance("LogosTests", 1, 0, "ThemeTestHelper", &themeTestHelper);
    static Resources resources;
    qmlRegisterSingletonInstance("LogosTests", 1, 0, "Resources", &resources);

    const QByteArray sourceDirBytes = sourceDir.toUtf8();
    const char* sourceDirPtr = sourceDirBytes.isEmpty()
        ? nullptr : sourceDirBytes.constData();

    return quick_test_main(
        argc, argv, "LogosDesignSystemTests", sourceDirPtr);
}

#include "main.moc"
