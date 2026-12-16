import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

MenuItem {
    id: root

    property color highlightColor: Theme.controls.menu.backgroundHover

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias labelItem: label
    readonly property alias backgroundItem: bg

    implicitHeight: Theme.controls.menuItem.height

    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: true

    contentItem: LogosText {
        id: label
        leftPadding: Theme.controls.menuItem.paddingX
        rightPadding: Theme.controls.menuItem.paddingX
        verticalAlignment: Text.AlignVCenter
        text: root.text
        color: root.enabled ? Theme.controls.menu.text : Theme.palette.textMuted
    }

    background: Rectangle {
        id: bg
        radius: Theme.controls.menu.radius
        color: root.highlighted || root.visualFocus ? root.highlightColor : "transparent"
        border.width: root.visualFocus ? Theme.size.borderWidth : 0
        border.color: Theme.controls.menu.borderFocus
    }

    HoverHandler {
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    LongPressToolTips {
        control: root
    }
}
