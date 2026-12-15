import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

Switch {
    id: root

    property color trackColorOn: Theme.palette.primary
    property color trackColorOff: Theme.palette.surface
    property color handleColor: Theme.palette.text
    property color handleColorOn: Theme.palette.primaryForeground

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
            radius: height / 2
            color: "transparent"
            border.width: root.visualFocus ? Theme.size.focusWidth : 0
            border.color: Theme.palette.focus
        }

        // The theme's "primary" gradient while on, unless the app chose
        // trackColorOn.
        LogosSurface {
            id: track
            slot: root.enabled && root.checked && Qt.colorEqual(root.trackColorOn, Theme.palette.primary)
                  ? "primary" : ""
            anchors.centerIn: parent
            width: Theme.controls.toggle.trackWidth
            height: Theme.controls.toggle.trackHeight
            radius: height / 2
            color: root.checked ? root.trackColorOn : root.trackColorOff
            border.color: Theme.palette.border
            border.width: Theme.size.borderWidth
            Behavior on color { ColorAnimation { duration: 120 } }

            Rectangle {
                id: handle
                width: parent.height - Theme.spacing.tiny
                height: width
                radius: height / 2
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
        color: root.enabled ? Theme.palette.text : Theme.palette.textMuted
    }

    LongPressToolTips {
        control: root
    }
}
