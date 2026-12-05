import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

// LogosTextField — a single-line text field.
//
// Public API:
//     text, placeholderText, placeholderTextColor, echoMode, validator, readOnly
//     suffix            a unit shown inside the field at its end, e.g. "TestToken"
//                       ("" for none). The text and the placeholder stop
//                       short of it, so they never run under it; a tap on it,
//                       or anywhere on the field, focuses the field.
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
    property color placeholderTextColor: Theme.palette.textTertiary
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
        radius: Theme.spacing.radiusSmall
        color: Theme.palette.backgroundSecondary
        border.width: Theme.size.borderWidth
        border.color: {
            if (input.validator && input.text.length > 0 && !input.acceptableInput)
                return Theme.palette.error
            if (input.activeFocus)
                return Theme.palette.overlayOrange
            return Theme.palette.backgroundElevated
        }

        // With a suffix, a tap on the field outside the text (on the suffix
        // or the padding) puts the cursor in it; the text takes its own taps.
        // Without one the field behaves as it always has.
        TapHandler {
            enabled: root.enabled && root.suffix.length > 0
            onTapped: input.forceActiveFocus()
        }
    }

    contentItem: Item {
        id: contentRow
        property alias input: input
        clip: true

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
            color: input.validator && input.text.length > 0 && !input.acceptableInput ? Theme.palette.error : Theme.palette.text
            echoMode: root.echoMode
            enabled: root.enabled
            activeFocusOnTab: true
            Accessible.description: root.suffix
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
