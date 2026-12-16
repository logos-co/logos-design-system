import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

// Public API (in addition to RadioButton's text / checked / clicked()):
//     activeColor   The dot, and the ring when checked (default: Theme.controls.radio.mark)
//     boxColor      Outer circle fill            (default: Theme.controls.radio.background)
//     borderColor   Outer ring color             (default: Theme.controls.radio.border)
//
// Read-only inspection aliases: indicatorItem, focusRingItem, labelItem.
//
// Example:
//     LogosRadioButton {
//         text: qsTr("Option A")
//         checked: true
//         onClicked: console.log("checked:", checked)
//     }
RadioButton {
    id: root

    property color activeColor: Theme.controls.radio.mark
    property color borderColor: Theme.controls.radio.border
    property color boxColor: Theme.controls.radio.background

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias indicatorItem: indicatorBox
    readonly property alias focusRingItem: focusRing
    readonly property alias labelItem: label

    spacing: Theme.spacing.small
    padding: Theme.spacing.tiny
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
        implicitWidth: Theme.controls.radio.indicatorSize
        implicitHeight: Theme.controls.radio.indicatorSize
        x: root.leftPadding
        y: root.topPadding + (root.availableHeight - height) / 2

        // Outer ring — solid focus color with a gap from the circle so it stays
        // visible against both the surface unchecked fill and the primary
        // checked fill (overlayOrange on surface was effectively invisible).
        Rectangle {
            id: focusRing
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: root.visualFocus ? Theme.size.focusWidth : 0
            border.color: Theme.controls.radio.borderFocus
        }

        Rectangle {
            id: indicatorBox
            anchors.centerIn: parent
            width: parent.width - Theme.spacing.tiny
            height: parent.height - Theme.spacing.tiny
            radius: width / 2
            color: root.boxColor
            border.color: root.checked ? root.activeColor : root.borderColor
            border.width: Theme.controls.radio.borderWidth

            Rectangle {
                anchors.centerIn: parent
                width: Theme.controls.radio.dotSize
                height: Theme.controls.radio.dotSize
                radius: Theme.spacing.tiny
                color: root.activeColor
                visible: root.checked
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
        color: root.enabled ? Theme.controls.radio.text : Theme.palette.textMuted
    }

    LongPressToolTips {
        control: root
    }
}
