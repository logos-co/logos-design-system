import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

Slider {
    id: root

    property color trackColor: Theme.controls.slider.track
    property color fillColor: Theme.controls.slider.fill
    property color handleColor: Theme.controls.slider.handle

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias trackItem: track
    readonly property alias fillItem: fill
    readonly property alias handleItem: handle

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitHandleWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitHandleHeight + topPadding + bottomPadding,
                             Theme.touch ? Theme.size.touchTarget : 0)

    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: true

    background: Rectangle {
        id: track
        x: root.leftPadding
        y: root.topPadding + root.availableHeight / 2 - height / 2
        implicitWidth: Theme.controls.slider.width
        implicitHeight: Theme.controls.slider.trackHeight
        width: root.availableWidth
        height: Theme.controls.slider.trackHeight
        radius: Theme.controls.slider.radius
        color: root.trackColor

        // The theme's "primary" gradient, unless the app chose fillColor.
        LogosSurface {
            id: fill
            slot: root.enabled && Qt.colorEqual(root.fillColor, Theme.controls.slider.fill) ? "primary" : ""
            width: root.visualPosition * parent.width
            height: parent.height
            color: root.fillColor
            radius: Theme.controls.slider.radius
        }
    }

    handle: Rectangle {
        id: handle
        x: root.leftPadding + root.visualPosition * (root.availableWidth - width)
        y: root.topPadding + root.availableHeight / 2 - height / 2
        implicitWidth: Theme.controls.slider.handleSize
        implicitHeight: Theme.controls.slider.handleSize
        radius: width / 2
        color: root.pressed ? Theme.controls.slider.handlePressed : root.handleColor
        border.color: root.visualFocus ? Theme.controls.slider.borderFocus : Theme.controls.slider.handleBorder
        border.width: root.visualFocus ? Theme.size.focusWidth : Theme.size.borderWidth
    }
}
