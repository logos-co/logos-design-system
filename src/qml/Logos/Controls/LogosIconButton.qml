import QtQuick
import QtQuick.Controls
import QtQuick.Effects

import Logos.Theme

// Public API:
//     iconSource    URL of the icon image (PNG/SVG). Empty hides the icon.
//     iconColor     tint applied to the icon (default = textTertiary, matches
//                   the figma's #969696 chip spec)
//     size          width/height of the button in px (default 40). At touch
//                   density a smaller one keeps its look inside a transparent
//                   margin that makes it Theme.size.touchTarget to tap
//     iconSize      icon width/height in px (default 20)
//     flat          hide the pill background/border — ghost icon button
//                   (default false)
//     pressed       read-only; true while the mouse is held, or while Space/
//                   Enter is held with keyboard focus. Non-flat pills use a
//                   distinct pressed fill (pressed wins over hover), matching
//                   LogosButton secondary.
//
// Read-only inspection aliases:
//     iconImage         the underlying Image element
//     backgroundItem    the pill Rectangle behind the icon
//     mouseAreaItem     the click target (used by tests)
//     _backgroundColor  d.backgroundColor; not for app use
//
// Signals:
//     clicked() on mouse click, or on Space/Enter release while focused.
//
// Joins the Tab focus chain; Space/Enter show pressed then emit clicked().
//
// Example:
//     LogosIconButton {
//         iconSource: Qt.resolvedUrl("icons/refresh-line.svg")
//         onClicked: backend.refresh()
//     }
Control {
    id: root

    property url   iconSource: ""
    property color iconColor: root.flat ? Theme.controls.iconButton.flat.icon : Theme.controls.iconButton.icon
    property int   size: Theme.controls.iconButton.size
    property int   iconSize: Theme.controls.iconButton.iconSize
    property bool  flat: false

    readonly property bool pressed: mouseArea.containsPress || d.keyboardPressed
    readonly property bool isActive: enabled && (root.pressed || root.hovered || root.activeFocus)
    readonly property alias iconImage: iconImg
    readonly property alias backgroundItem: bg
    readonly property alias mouseAreaItem: mouseArea
    readonly property var _backgroundColor: d.backgroundColor

    signal clicked()

    QtObject {
        id: d
        property bool keyboardPressed: false
        readonly property real touchMargin: Theme.touch
            ? Math.max(0, (Theme.size.touchTarget - root.size) / 2) : 0

        function backgroundColor(enabled, pressed, hovered, focused) {
            if (!enabled)
                return Theme.palette.backgroundButton
            if (pressed)
                return Theme.controls.iconButton.backgroundPressed
            if (hovered || focused)
                return Theme.controls.iconButton.backgroundHover
            return Theme.controls.iconButton.background
        }

        function isActivateKey(key) {
            return key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space
        }

        function emitClicked() {
            if (!root.enabled)
                return
            root.clicked()
        }
    }

    onActiveFocusChanged: {
        if (!activeFocus)
            d.keyboardPressed = false
    }

    implicitWidth: size + 2 * d.touchMargin
    implicitHeight: size + 2 * d.touchMargin
    topInset: d.touchMargin
    bottomInset: d.touchMargin
    leftInset: d.touchMargin
    rightInset: d.touchMargin
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: true
    opacity: enabled ? 1.0 : 0.4

    Accessible.role: Accessible.Button
    Accessible.onPressAction: d.emitClicked()

    Keys.onPressed: function(event) {
        if (!d.isActivateKey(event.key) || event.isAutoRepeat)
            return
        d.keyboardPressed = root.enabled
        event.accepted = true
    }

    Keys.onReleased: function(event) {
        if (!d.isActivateKey(event.key) || event.isAutoRepeat)
            return
        if (d.keyboardPressed) {
            d.keyboardPressed = false
            d.emitClicked()
        }
        event.accepted = true
    }

    background: Rectangle {
        id: bg
        visible: !root.flat
        color: d.backgroundColor(root.enabled, root.pressed, root.hovered, root.activeFocus)
        radius: Theme.controls.iconButton.radius
        border.color: root.isActive ? Theme.controls.iconButton.borderActive : Theme.controls.iconButton.border
        // A theme without outlines still shows the active ring, as a button does.
        border.width: root.isActive ? Math.max(Theme.controls.iconButton.borderWidth, Theme.size.borderWidth)
                                    : Theme.controls.iconButton.borderWidth
        antialiasing: true
    }

    contentItem: Item {
        Item {
            id: iconHolder
            anchors.centerIn: parent
            width: root.iconSize
            height: root.iconSize

            Image {
                id: iconImg
                anchors.fill: parent
                source: root.iconSource
                sourceSize: Qt.size(parent.width * 2, parent.height * 2)
                fillMode: Image.PreserveAspectFit
                visible: false
            }
            MultiEffect {
                anchors.fill: iconImg
                source: iconImg
                colorization: 1.0
                colorizationColor: root.iconColor
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: root.forceActiveFocus()
        onClicked: d.emitClicked()
    }

    LongPressToolTips {
        control: root
        source: mouseArea
    }
}
