#pragma once

#include <QObject>
#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

// What QML can't read of an item's size. Used by the controls; not API.
class ItemSizing : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit ItemSizing(QObject* parent = nullptr);

    // True when the item's width was assigned or bound, as opposed to one a
    // layout, a TabBar say, gives an item without one.
    Q_INVOKABLE bool hasOwnWidth(QQuickItem* item) const;
};
