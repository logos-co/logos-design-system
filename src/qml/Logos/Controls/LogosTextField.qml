import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

// LogosTextField — a single-line text field.
//
// Public API:
//     text, placeholderText, placeholderTextColor, echoMode, validator, readOnly
//     textColor         (default Theme.controls.field.text; invalid input is
//                       Theme.palette.error)
//     suffix            a unit shown inside the field at its end, e.g. "TestToken"
//                       ("" for none). The text and the placeholder stop
//                       short of it, so they never run under it; a tap on it
//                       focuses the field.
//     suffixColor       (default Theme.palette.textSecondary)
//     textInput         the inner TextInput, for cursorPosition, select() and the like
//
// Read-only inspection aliases:
//     placeholderItem, backgroundItem, suffixItem
//
// Example:
//     LogosTextField {
//         Layout.fillWidth: true
//         placeholderText: "0.00"
//         suffix: "TestToken"
//         validator: DoubleValidator { bottom: 0 }
//     }
Control {
    id: root

    // --- Public API ---
    property alias text: input.text
    property string placeholderText: ""
    property color textColor: Theme.controls.field.text
    property color placeholderTextColor: Theme.controls.field.placeholder
    property int echoMode: TextInput.Normal
    property alias validator: input.validator
    property alias readOnly: input.readOnly
    property string suffix: ""
    property color suffixColor: Theme.palette.textSecondary

    /** Expose the inner TextInput for advanced use (cursorPosition, select, etc.) */
    readonly property alias textInput: input

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias placeholderItem: placeholder
    readonly property alias backgroundItem: bg
    readonly property alias suffixItem: suffixLabel

    QtObject {
        id: d
        readonly property bool invalid: input.validator !== null && input.text.length > 0
                                        && !input.acceptableInput
    }

    implicitWidth: Theme.controls.field.width
    implicitHeight: Theme.controls.field.height
    leftPadding: Theme.controls.field.paddingX
    rightPadding: Theme.controls.field.paddingX
    clip: true

    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: true
    // Focus handed to the field (forceActiveFocus, tab, key navigation) lands on
    // the wrapper control; the editor is where it must end up.
    onActiveFocusChanged: if (activeFocus)
        input.forceActiveFocus()

    background: Rectangle {
        id: bg
        radius: Theme.controls.field.radius
        color: Theme.controls.field.background
        // A theme without outlines still shows focus and invalid input.
        border.width: d.invalid || input.activeFocus
                      ? Math.max(Theme.controls.field.borderWidth, Theme.size.borderWidth)
                      : Theme.controls.field.borderWidth
        border.color: {
            if (d.invalid)
                return Theme.palette.error
            if (input.activeFocus)
                return Theme.controls.field.borderFocus
            return Theme.controls.field.border
        }
    }

    contentItem: Item {
        id: contentRow
        property alias input: input
        clip: true

        // With a suffix, a tap on it (or the gap before it) puts the cursor
        // in the field; the text takes its own taps. Here, with the suffix,
        // so that replacing the background keeps it.
        TapHandler {
            enabled: root.enabled && root.suffix.length > 0
            onTapped: input.forceActiveFocus()
        }

        // Where the text ends: before the suffix and the gap to it.
        readonly property real textRight: suffixLabel.visible
            ? suffixLabel.width + Theme.spacing.small : 0

        LogosText {
            id: placeholder
            anchors.fill: parent
            anchors.rightMargin: contentRow.textRight
            verticalAlignment: Text.AlignVCenter
            text: root.placeholderText
            color: root.placeholderTextColor
            font.pixelSize: Theme.typography.secondaryText
            elide: Text.ElideRight
            visible: input.text.length === 0
        }

        TextInput {
            id: input
            clip: true
            anchors.fill: parent
            anchors.rightMargin: contentRow.textRight
            verticalAlignment: Text.AlignVCenter
            font.family: Theme.typography.publicSans
            font.pixelSize: Theme.typography.secondaryText
            color: input.validator && input.text.length > 0 && !input.acceptableInput ? Theme.palette.error : root.textColor
            echoMode: root.echoMode
            enabled: root.enabled
            selectByMouse: true
            activeFocusOnTab: true
            Accessible.description: root.suffix

            ContextMenu.menu: LogosTextContextMenu {
                editor: input
            }
        }

        LogosText {
            id: suffixLabel
            visible: root.suffix.length > 0
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            // Never more than half the field, so there is room to type.
            width: Math.min(implicitWidth, contentRow.width / 2)
            text: root.suffix
            elide: Text.ElideRight
            font.family: Theme.typography.publicSans
            font.pixelSize: Theme.typography.secondaryText
            color: root.enabled ? root.suffixColor : Theme.palette.textMuted
            Accessible.ignored: true
        }
    }
}
