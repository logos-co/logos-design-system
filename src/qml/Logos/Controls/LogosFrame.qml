import QtQuick
import QtQuick.Controls

import Logos.Theme

Frame {
    id: root

    property color borderColor: Theme.controls.card.border
    property color backgroundColor: Theme.controls.card.background
    property real radius: Theme.controls.card.radius
    // Internal: Qt Quick's software renderer draws nothing of an item with a
    // layer.effect, so there a card goes without its shadow. Tests set it.
    property bool _shadows: GraphicsInfo.api !== GraphicsInfo.Software

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias backgroundItem: bg

    padding: Theme.spacing.medium

    background: Rectangle {
        id: bg
        color: root.backgroundColor
        border.color: root.borderColor
        border.width: Theme.controls.card.borderWidth
        radius: root.radius
        layer.enabled: root._shadows && Theme.controls.card.shadow.a > 0
        layer.effect: CardShadow { style: Theme.controls.card }
    }
}
