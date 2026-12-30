#pragma once

#include <QBrush>
#include <QColor>
#include <QHash>
#include <QImage>
#include <QRectF>
#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

namespace Logos {

// The installed themes and the current one, once for the whole process.
// Every QML engine's Theme reads it through ThemeRegistry, so a switch or an
// install shows in every view at once. Only the host switches (ThemeManager).
// Link the design system once per process: a second copy has its own store.
class ThemeStore : public QObject
{
    Q_OBJECT

public:
    static ThemeStore* instance();

    static constexpr qint64 maxDocumentBytes = 64 * 1024;
    // Every theme but Dark: the built-in ones (Light, High contrast) first,
    // then each added directory's. Each is { id, name, author, mode, palette,
    // builtin }.
    QVariantList themes() const { return m_themes; }
    static QStringList paletteTokens();
    void addDirectory(const QString& dir);
    void rescan();
    // Where the choice is saved, an ini file the host picks; unset, it isn't saved.
    void setChoiceFile(const QString& path);
    // The theme shown: one being previewed, else the saved choice, or "dark"
    // while that theme isn't installed.
    QString current() const;
    // The saved choice, shown unless a preview is.
    QString saved() const { return m_saved; }
    // Show and save `id`, ending a preview.
    bool setCurrent(const QString& id);
    // Show `id` without saving it, until setCurrent() or endPreview(), or
    // until it is no longer installed. A restart shows the saved one.
    bool preview(const QString& id);
    void endPreview();
    bool hasTheme(const QString& id) const;
    QString directoryOf(const QString& id) const;
    QVariantMap palette(const QString& id) const;
    QVariantMap palette() const { return m_palette; }
    QColor color(const QString& token) const { return m_palette.value(token).value<QColor>(); }

    // The parts of the screen a theme may paint with a gradient, by slot
    // (docs/themes.md). A theme's gradients are its own: none comes from Dark,
    // and the built-in themes have none.
    static constexpr int minGradientStops = 2;
    static constexpr int maxGradientStops = 8;
    static QStringList gradientSlots();
    // The palette colour drawn on a slot, which install checks it against.
    static QString gradientForeground(const QString& slot);
    // A theme's gradients as drawn: a stop with alpha is already laid over
    // the slot's palette colour (`background`, or `primary` over it), so QML
    // and C++ paint the same colours, over anything while `background` is
    // opaque.
    QVariantMap gradients(const QString& id) const;
    QVariantMap gradients() const { return m_gradients; }
    bool hasGradient(const QString& slot) const { return m_gradients.contains(slot); }
    // For painting `area` in C++: the current theme's gradient for `slot`, as
    // drawn, else `fallback`. Paint with it alone (a `background` with alpha
    // still lets through what is under it). Pass
    // the whole window as `area` for "background", so the pieces painted in
    // C++ and QML line up.
    QBrush brush(const QString& slot, const QRectF& area, const QColor& fallback) const;

    // A theme's component styles (docs/themes.md), only what it changes:
    // { kind: { key, variant: { key } } }, a colour as a QColor, a length as
    // a number; every group it sets a colour in filled in. The rest is each
    // control's default.
    QVariantMap components(const QString& id) const;
    QVariantMap components() const { return m_components; }
    // The same for a theme as parseDocument() gives it.
    static QVariantMap componentsOf(const QVariantMap& theme);
    // What a theme may style, with each default: [{ kind, variant, key,
    // type, min, max, default }]. A colour's default is a palette colour,
    // "@key" or "#RRGGBBAA"; a length's a metric or a number.
    static QVariantList componentDefaults();
    // Mistakes in that table, for the tests: none.
    static QStringList componentTableProblems();

    // A theme's icons by LogosIcons name, as image://logos-icons/… URLs: only
    // those its pack replaces (docs/themes.md, "Icons").
    QVariantMap icons(const QString& id) const { return m_icons.value(id); }
    QVariantMap icons() const { return m_currentIcons; }

    // Theme's sizes for C++ (QSS, widgets): "spacing.small", "size.controlLarge",
    // "typography.primaryText". Only those the same in every view: a phone's
    // titles and touch's badge text are QML's. 0 for an unknown token.
    static QStringList metricTokens();
    static int metric(const QString& token);

    // How big controls are: "compact", "comfortable" or "touch", smallest
    // first. The saved choice, or the platform's default (touch on phones and
    // tablets).
    static QStringList densities();
    static QString defaultDensity();
    QString density() const;
    // The saved choice, "" while it follows the platform's default.
    QString densityChoice() const;
    // "" goes back to the platform's default. False for an unknown density.
    bool setDensity(const QString& density);

    // A theme's background picture (docs/themes.md, "Pictures"): the colour
    // laid over it when it sets none, and how strongly, from `strength` up,
    // so what shows on the page reads on every part of `image`. `theme` as
    // parseDocument() reads it: its palette, gradients and components.
    // Install stores it; the host's image provider checks it again.
    static QColor pictureTint(const QVariantMap& palette);
    static double pictureTintStrength(const QImage& image, const QVariantMap& theme,
                                      const QColor& tint, double strength);
    // `messages`, capped as parseDocument() caps them, with `message` first.
    static QStringList withFirst(QStringList messages, const QString& message);

    // Strict (installing): a bad colour value is an error, not a warning.
    enum class Validation { Lenient, Strict };
    static QVariantMap parseDocument(const QByteArray& data,
                                     Validation validation = Validation::Lenient);

signals:
    void themesChanged();
    void currentChanged();
    void paletteChanged();
    void gradientsChanged();
    void componentsChanged();
    void iconsChanged();
    void densityChanged();
    void densityChoiceChanged();
    void savedChanged();

private:
    ThemeStore();
    void settle(const QString& shownBefore);

    QStringList m_dirs;
    QVariantList m_themes;
    QHash<QString, QString> m_sources;   // id -> directory
    QString m_choiceFile;
    QString m_saved;
    QString m_preview;   // "" = none
    QString m_density;   // "" = the platform's default
    QVariantMap m_palette;
    QVariantMap m_gradients;
    QVariantMap m_components;
    QHash<QString, QVariantMap> m_icons;   // id -> name -> URL
    QVariantMap m_currentIcons;
};

} // namespace Logos
