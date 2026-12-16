import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

Switch {
    id: root

    property color trackColorOn: Theme.controls.toggle.trackChecked
    property color trackColorOff: Theme.controls.toggle.track
    property color handleColor: Theme.controls.toggle.handle
    property color handleColorOn: Theme.controls.toggle.handleChecked

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias indicatorItem: track
    readonly property alias handleItem: handle
    readonly property alias labelItem: label
    readonly property alias focusRingItem: focusRing

    spacing: Theme.spacing.small
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding,
                            Theme.touch ? Theme.size.touchTarget : 0)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding,
                             implicitIndicatorHeight + topPadding + bottomPadding,
                             Theme.touch ? Theme.size.touchTarget : 0)
    opacity: enabled ? 1.0 : 0.5

    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: true

    indicator: Item {
        id: indicatorBox
        implicitWidth: Theme.controls.toggle.width
        implicitHeight: Theme.controls.toggle.height
        x: root.leftPadding
        y: root.topPadding + (root.availableHeight - height) / 2

        // Outer ring — solid focus color with a gap from the track so it stays
        // visible against both the dark off track and the primary on fill.
        Rectangle {
            id: focusRing
            anchors.fill: parent
            radius: Math.min(height / 2, Theme.controls.toggle.radius)
            color: "transparent"
            border.width: root.visualFocus ? Theme.size.focusWidth : 0
            border.color: Theme.controls.toggle.borderFocus
        }

        // The theme's "primary" gradient while on, unless the app chose
        // trackColorOn.
        LogosSurface {
            id: track
            slot: root.enabled && root.checked && Qt.colorEqual(root.trackColorOn, Theme.controls.toggle.trackChecked)
                  ? "primary" : ""
            anchors.centerIn: parent
            width: Theme.controls.toggle.trackWidth
            height: Theme.controls.toggle.trackHeight
            radius: Math.min(height / 2, Theme.controls.toggle.radius)
            color: root.checked ? root.trackColorOn : root.trackColorOff
            border.color: Theme.controls.toggle.border
            border.width: Theme.controls.toggle.borderWidth
            Behavior on color { ColorAnimation { duration: 120 } }

            Rectangle {
                id: handle
                width: parent.height - Theme.spacing.tiny
                height: width
                radius: Math.min(height / 2, Theme.controls.toggle.radius)
                color: root.checked ? root.handleColorOn : root.handleColor
                x: root.checked
                   ? parent.width - width - Theme.spacing.tiny / 2
                   : Theme.spacing.tiny / 2
                y: Theme.spacing.tiny / 2
                Behavior on x { NumberAnimation { duration: 120 } }
            }
        }
    }

    contentItem: LogosText {
        id: label
        // A control narrower than its label wraps it rather than running past
        // its edge.
        wrapMode: Text.Wrap
        leftPadding: root.indicator.width + root.spacing
        verticalAlignment: Text.AlignVCenter
        text: root.text
        color: root.enabled ? Theme.controls.toggle.text : Theme.palette.textMuted
    }

    LongPressToolTips {
        control: root
    }
}
