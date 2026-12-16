import QtQuick
import QtQuick.Controls
import QtQuick.Effects

import Logos.Theme
import Logos.Controls

// TabButton themed for use inside LogosTabBar.
//
// Public API (in addition to TabButton's own text/checked):
//     iconSource        URL of the leading icon (use this instead of icon.source)
//     activeColor       text + icon color when checked   (default: Theme.controls.tab.textChecked)
//     inactiveColor     text + icon color when unchecked (default: Theme.controls.tab.text)
TabButton {
    id: root

    property color activeColor: Theme.controls.tab.textChecked
    property color inactiveColor: Theme.controls.tab.text
    property url iconSource: ""

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias iconItem: iconHolder
    readonly property alias labelItem: labelText
    readonly property alias underlineItem: underline

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding,
                            Theme.touch ? Theme.size.touchTarget : 0)
    implicitHeight: Theme.controls.tab.height
    spacing: Theme.controls.tab.spacing
    leftPadding: Theme.controls.tab.paddingX
    rightPadding: Theme.controls.tab.paddingX
    topPadding: Theme.spacing.tiny
    bottomPadding: Theme.spacing.tiny

    font.family: Theme.typography.publicSans
    font.pixelSize: Theme.typography.primaryText
    font.weight: Theme.typography.weightMedium

    icon.width: Theme.controls.tab.iconSize
    icon.height: Theme.controls.tab.iconSize

    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: true

    // Keyboard focus uses a low-opacity underline (not a focus rectangle).
    // Selected state is drawn by LogosTabBar's sliding indicator.
    background: Item {
        Rectangle {
            id: underline
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Theme.controls.tab.underlineHeight
            radius: height / 2
            color: root.visualFocus && !root.checked
                   ? Theme.controls.tab.borderFocus
                   : "transparent"
        }
    }

    contentItem: Item {
        implicitWidth: contentRow.implicitWidth
        implicitHeight: contentRow.implicitHeight

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: root.spacing

            Item {
                id: iconHolder

                visible: root.iconSource.toString().length > 0
                width: root.icon.width
                height: root.icon.height
                anchors.verticalCenter: parent.verticalCenter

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
                    colorizationColor: root.checked ? root.activeColor : root.inactiveColor
                }
            }

            LogosText {
                id: labelText
                text: root.text
                font: root.font
                color: root.checked ? root.activeColor : root.inactiveColor
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    HoverHandler {
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    LongPressToolTips {
        control: root
    }
}
