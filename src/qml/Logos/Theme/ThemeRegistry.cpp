#include "ThemeRegistry.h"
#include "ThemeStore.h"

ThemeRegistry::ThemeRegistry(QObject* parent)
    : QObject(parent)
{
    auto* store = Logos::ThemeStore::instance();
    connect(store, &Logos::ThemeStore::themesChanged, this, &ThemeRegistry::themesChanged);
    connect(store, &Logos::ThemeStore::currentChanged, this, &ThemeRegistry::currentChanged);
    connect(store, &Logos::ThemeStore::paletteChanged, this, &ThemeRegistry::paletteChanged);
    connect(store, &Logos::ThemeStore::gradientsChanged, this, &ThemeRegistry::gradientsChanged);
    connect(store, &Logos::ThemeStore::componentsChanged, this, &ThemeRegistry::componentsChanged);
    connect(store, &Logos::ThemeStore::densityChanged, this, &ThemeRegistry::densityChanged);
}

QVariantList ThemeRegistry::themes() const
{
    return Logos::ThemeStore::instance()->themes();
}

QStringList ThemeRegistry::paletteTokens() const
{
    return Logos::ThemeStore::paletteTokens();
}

QString ThemeRegistry::current() const
{
    return Logos::ThemeStore::instance()->current();
}

QVariantMap ThemeRegistry::palette() const
{
    return Logos::ThemeStore::instance()->palette();
}

QVariantMap ThemeRegistry::gradients() const
{
    return Logos::ThemeStore::instance()->gradients();
}

QStringList ThemeRegistry::gradientSlots() const
{
    return Logos::ThemeStore::gradientSlots();
}

QVariantMap ThemeRegistry::components() const
{
    return Logos::ThemeStore::instance()->components();
}

QString ThemeRegistry::density() const
{
    return Logos::ThemeStore::instance()->density();
}

QStringList ThemeRegistry::densities() const
{
    return Logos::ThemeStore::densities();
}

QVariantMap ThemeRegistry::paletteOf(const QString& id) const
{
    return Logos::ThemeStore::instance()->palette(id);
}

QVariantMap ThemeRegistry::gradientsOf(const QString& id) const
{
    return Logos::ThemeStore::instance()->gradients(id);
}

QVariantMap ThemeRegistry::componentsOf(const QString& id) const
{
    return Logos::ThemeStore::instance()->components(id);
}
