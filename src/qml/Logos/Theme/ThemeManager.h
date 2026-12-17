#pragma once

#include <QByteArray>
#include <QDateTime>
#include <QObject>
#include <QPointF>
#include <QSizeF>
#include <QString>
#include <QThreadPool>
#include <QUrl>
#include <QVariantMap>

class QQmlEngine;
class QQuickItem;

namespace Logos {

// The host's control over themes: install a user's theme.json into a
// directory the host chooses, and switch the theme for the whole process.
// Not a QML type; the host gives it to its own UI only.
class ThemeManager : public QObject
{
    Q_OBJECT
    // For a host's density setting: the saved choice, "" while it follows
    // the platform's default, which is defaultDensity.
    Q_PROPERTY(QString densityChoice READ densityChoice NOTIFY densityChoiceChanged)
    Q_PROPERTY(QString defaultDensity READ defaultDensity CONSTANT)
    // The saved theme, shown unless a preview is (preview()).
    Q_PROPERTY(QString saved READ saved NOTIFY savedChanged)
    // The current theme's background picture, for the host's own surfaces
    // only (docs/themes.md, "Pictures"); empty when it has none. Needs
    // addPictureProvider() on the engine that shows it.
    Q_PROPERTY(QUrl picture READ picture NOTIFY pictureChanged)

public:
    // `dir` must be absolute. ThemeStore reads themes from it, and the choice
    // of theme and density is saved in <dir>/theme.ini.
    explicit ThemeManager(const QString& dir, QObject* parent = nullptr);
    ~ThemeManager() override;

    // Read and validate the local file as install() does, writing nothing,
    // so a host can show it and ask before installing. `replaces` is the
    // name of the theme with the same id installed in <dir>, else "". Every
    // key is there; id, name and author are "" if the file wasn't read that far.
    // A picture is decoded and measured, not stored: one that doesn't fit in
    // 8 MiB once stored is refused by install() alone.
    //
    // Returns { ok, id, name, author, replaces, errors: [string], warnings: [string] }.
    Q_INVOKABLE QVariantMap check(const QUrl& file) const;

    // check(), off the GUI thread, for a host's own "add a theme": a picture
    // can take a large part of a second to decode. `checked` brings the
    // result, with check()'s keys; a later call drops an earlier one's. The
    // picture is also stored as install() stores it, so one that won't fit is
    // refused here, and install() of the same file, unchanged since (its size
    // and time), writes what was checked without reading it again.
    Q_INVOKABLE void startCheck(const QUrl& file);

    // Validate the local file strictly and copy it to <dir>/<id>/theme.json,
    // with its picture, if it has one, as background.jpg beside it.
    // A theme with the same id installed there is replaced only if
    // `replacing` is that id, the one the user agreed to replace. Nothing is
    // written if it is invalid, or if another directory already provides the
    // id. On success the theme is listed at once; it isn't selected.
    //
    // Returns { ok, id, name, errors: [string], warnings: [string] }.
    Q_INVOKABLE QVariantMap install(const QUrl& file, const QString& replacing = QString()) const;

    // Delete a theme installed in <dir>. Dark and themes from other
    // directories can't be removed. Removing the saved theme switches to
    // Dark, ending any preview; removing one being previewed ends the preview.
    //
    // Returns { ok, id, name, errors: [string] }.
    Q_INVOKABLE QVariantMap remove(const QString& id) const;

    // A listed theme's picture, as `picture` gives the current one's: for a
    // preview. Empty when it has none.
    Q_INVOKABLE QUrl pictureOf(const QString& id) const;
    QUrl picture() const;
    // Lets `engine` show the URLs above: image://logos-theme/<id>/<key>, the
    // picture under its tint, scaled to cover the requested size, read and
    // checked off the GUI thread once for each size while its theme is
    // shown, and shared by every view asking for that size. Only on the host's
    // own engines: never one that shows an app's views. Show it with
    // `cache: false`: Qt's image cache is one per process and is looked in
    // before an engine's providers, so a cached copy would reach any engine.
    static void addPictureProvider(QQmlEngine* engine);

    // Switch every view to `id` and save it. False for an unknown id.
    Q_INVOKABLE bool select(const QString& id) const;

    // Switch every view to `id` without saving it, so the user can try it:
    // select() keeps it, endPreview() goes back to the saved theme, and so do
    // a restart and removing it. False for an unknown id.
    Q_INVOKABLE bool preview(const QString& id) const;
    Q_INVOKABLE void endPreview() const;
    QString saved() const;

    // Size every view's controls for `density` ("compact", "comfortable" or
    // "touch") and save it; "" goes back to the platform's default (touch on
    // phones and tablets). False for an unknown density.
    Q_INVOKABLE bool setDensity(const QString& density) const;
    QString densityChoice() const;
    QString defaultDensity() const;

    // Keep the Theme in `viewRoot`'s engine told the view's width, so its
    // layouts and touch sizes follow it (Theme.viewWidth, Theme.viewClass),
    // and from Qt 6.9 its window's safe area (Theme.safeAreaTop/Bottom). Call
    // once per view, with the root item the view sizes to. A QQuickWidget's
    // window is offscreen: its host sets the safe area itself.
    static void followViewWidth(QQuickItem* viewRoot);

    // For a host that builds one window from several views, as Basecamp's
    // sidebar and tabs: where `viewRoot`'s view sits in that window, and the
    // window's size (Theme.windowOffset, Theme.windowSize), so a background
    // gradient runs across the whole window instead of restarting in each
    // view. Call again whenever either changes. It is kept per QML engine, as
    // followViewWidth's width is: views sharing an engine share it.
    static void placeView(QQuickItem* viewRoot, const QPointF& offset, const QSizeF& windowSize);

signals:
    void checked(const QUrl& file, const QVariantMap& result);
    void densityChoiceChanged();
    void pictureChanged();
    void savedChanged();

private:
    // `data` is what to install as theme.json, and `picture` its picture;
    // with `picture` null, as for check(), the picture isn't encoded.
    QVariantMap read(const QUrl& file, QByteArray* data, QByteArray* picture) const;
    static QVariantMap prepare(const QUrl& file, const QString& dir, QByteArray* data,
                               QByteArray* picture);
    QVariantMap settle(QVariantMap out) const;

    // The last startCheck()'s that passed, until install() writes it.
    struct Checked
    {
        QUrl file;
        qint64 size = -1;
        QDateTime modified;
        QVariantMap prepared;
        QByteArray data;
        QByteArray picture;
    };

    QString m_dir;
    QThreadPool m_pool;
    int m_checks = 0;
    mutable Checked m_checked;
};

} // namespace Logos
