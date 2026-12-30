import QtQuick

import Logos.Theme
import Logos.Controls

// Internal. The ‹ or › over an end of a tab bar whose tabs reach out of view
// there. It fades the tabs it covers into the bar's edge, so it reads as the
// edge rather than as one more tab. As tall as what it is in.
LogosAbstractButton {
    id: root

    property url iconSource: ""
    // The end of the bar it sits at: true for the right one.
    property bool atEnd: false
    // The bar's colour, which it fades to.
    property color edgeColor: Theme.palette.background
    // How far in from its end of the bar it and its fade reach.
    readonly property real cover: width + Theme.spacing.large

    anchors.verticalCenter: parent.verticalCenter
    // Left is left, in a mirrored bar too.
    LayoutMirroring.enabled: false
    implicitWidth: Math.max(Math.min(Theme.controls.iconButton.size, parent.height),
                            Theme.touch ? Theme.size.touchTarget : 0)
    implicitHeight: implicitWidth
    opacity: enabled ? 1.0 : 0.4
    // The tab bar already moves between tabs from the keyboard.
    focusPolicy: Qt.NoFocus
    activeFocusOnTab: false

    contentItem: Item {
        LogosIcon {
            anchors.centerIn: parent
            width: Theme.controls.iconButton.iconSize
            height: width
            source: root.iconSource
            color: Theme.controls.iconButton.flat.icon
            // Exactly that, whatever the file's own colour.
            contrast: -1
            brightness: 0.5
        }
    }

    Rectangle {
        z: -1
        anchors.verticalCenter: parent.verticalCenter
        height: root.parent.height
        width: root.cover
        x: root.atEnd ? root.width - width : 0
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0.0
                color: root.atEnd ? Qt.rgba(root.edgeColor.r, root.edgeColor.g, root.edgeColor.b, 0)
                                  : root.edgeColor
            }
            GradientStop {
                position: root.atEnd ? 0.4 : 0.6
                color: root.edgeColor
            }
            GradientStop {
                position: 1.0
                color: root.atEnd ? root.edgeColor
                                  : Qt.rgba(root.edgeColor.r, root.edgeColor.g, root.edgeColor.b, 0)
            }
        }
    }
}
