import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

SpinBox {
    id: root

    property color backgroundColor: Theme.controls.field.background
    property color borderColor: Theme.controls.field.spinBox.border
    property color buttonColor: Theme.controls.field.spinBox.button

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias backgroundItem: bg
    readonly property alias contentLabel: input

    implicitHeight: Theme.controls.spinBox.height
    editable: true

    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: true

    background: Rectangle {
        id: bg
        color: root.backgroundColor
        border.color: root.visualFocus || input.activeFocus
                      ? Theme.controls.field.borderFocus : root.borderColor
        // A theme without outlines still shows focus.
        border.width: root.visualFocus || input.activeFocus
                      ? Math.max(Theme.controls.field.borderWidth, Theme.size.borderWidth)
                      : Theme.controls.field.borderWidth
        radius: Theme.controls.field.radius
    }

    contentItem: TextInput {
        id: input
        text: root.displayText
        font.family: Theme.typography.publicSans
        font.pixelSize: Theme.typography.primaryText
        color: Theme.controls.field.text
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        leftPadding: Theme.spacing.small
        rightPadding: Theme.spacing.small
        readOnly: !root.editable
        validator: root.validator
        inputMethodHints: Qt.ImhFormattedNumbersOnly
        selectByMouse: true
        activeFocusOnTab: true

        ContextMenu.menu: LogosTextContextMenu {
            editor: input
        }
    }

    up.indicator: Rectangle {
        x: parent.width - width
        height: parent.height
        implicitWidth: Theme.controls.spinBox.buttonWidth
        color: root.up.pressed ? Theme.controls.field.spinBox.buttonPressed : root.buttonColor
        radius: Theme.controls.field.radius

        LogosText {
            anchors.centerIn: parent
            text: "+"
            color: Theme.controls.field.spinBox.buttonText
        }
    }

    down.indicator: Rectangle {
        x: 0
        height: parent.height
        implicitWidth: Theme.controls.spinBox.buttonWidth
        color: root.down.pressed ? Theme.controls.field.spinBox.buttonPressed : root.buttonColor
        radius: Theme.controls.field.radius

        LogosText {
            anchors.centerIn: parent
            text: "−"
            color: Theme.controls.field.spinBox.buttonText
        }
    }
}
