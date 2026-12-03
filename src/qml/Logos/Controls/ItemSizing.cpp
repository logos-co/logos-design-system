#include "ItemSizing.h"

namespace {
// QQuickItem::widthValid() is protected. A pointer to it, taken in a
// subclass, calls it on any item without Qt's private headers.
struct WidthValid : QQuickItem
{
    static bool of(const QQuickItem* item) { return (item->*(&WidthValid::widthValid))(); }
};
}

ItemSizing::ItemSizing(QObject* parent)
    : QObject(parent)
{
}

bool ItemSizing::hasOwnWidth(QQuickItem* item) const
{
    return item && WidthValid::of(item);
}
