import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

// For fixed-height regions (modal dialogs, sidebars) where you don't want the
// area to expand, wrap it in a ScrollView so overflow scrolls instead of clips:
//
//     ScrollView {
//         width: 300; height: 120
//         LogosTextArea { placeholderText: "..." }
//     }
TextArea {
    id: root

    property color borderColor: Theme.controls.field.textArea.border
    property color backgroundColor: Theme.controls.field.background
    property color focusBorderColor: Theme.controls.field.textArea.borderFocus

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias backgroundItem: bg

    color: Theme.controls.field.text
    placeholderTextColor: Theme.controls.field.placeholder
    font.family: Theme.typography.publicSans
    font.pixelSize: Theme.typography.primaryText
    selectByMouse: true
    wrapMode: TextEdit.Wrap

    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: true

    leftPadding: Theme.spacing.medium
    rightPadding: Theme.spacing.medium
    topPadding: Theme.spacing.small
    bottomPadding: Theme.spacing.small

    ContextMenu.menu: LogosTextContextMenu {
        editor: root
    }

    background: Rectangle {
        id: bg
        color: root.backgroundColor
        border.color: root.activeFocus || root.visualFocus ? root.focusBorderColor : root.borderColor
        // A theme without outlines still shows focus.
        border.width: root.activeFocus || root.visualFocus
                      ? Math.max(Theme.controls.field.borderWidth, Theme.size.borderWidth)
                      : Theme.controls.field.borderWidth
        radius: Theme.controls.field.radius
    }
}
