#pragma once

#include <QByteArray>
#include <QObject>
#include <QPointF>
#include <QSizeF>
#include <QString>
#include <QUrl>
#include <QVariantMap>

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

public:
    // `dir` must be absolute. ThemeStore reads themes from it, and the choice
    // of theme and density is saved in <dir>/theme.ini.
    explicit ThemeManager(const QString& dir, QObject* parent = nullptr);

    // Read and validate the local file as install() does, writing nothing,
    // so a host can show it and ask before installing. `replaces` is the
    // name of the theme with the same id installed in <dir>, else "". Every
    // key is there; id, name and author are "" if the file wasn't read that far.
    //
    // Returns { ok, id, name, author, replaces, errors: [string], warnings: [string] }.
    Q_INVOKABLE QVariantMap check(const QUrl& file) const;

    // Validate the local file strictly and copy it to <dir>/<id>/theme.json.
    // A theme with the same id installed there is replaced only if
    // `replacing` is that id, the one the user agreed to replace. Nothing is
    // written if it is invalid, or if another directory already provides the
    // id. On success the theme is listed at once; it isn't selected.
    //
    // Returns { ok, id, name, errors: [string], warnings: [string] }.
    Q_INVOKABLE QVariantMap install(const QUrl& file, const QString& replacing = QString()) const;

    // Delete a theme installed in <dir>. Dark and themes from other
    // directories can't be removed. Removing the current theme switches to Dark.
    //
    // Returns { ok, id, name, errors: [string] }.
    Q_INVOKABLE QVariantMap remove(const QString& id) const;

    // Switch every view to `id` and save it. False for an unknown id.
    Q_INVOKABLE bool select(const QString& id) const;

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
    void densityChoiceChanged();

private:
    QVariantMap read(const QUrl& file, QByteArray* data) const;

    QString m_dir;
};

} // namespace Logos
