import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

// LogosTextContextMenu — self-contained in-view Popup.Item text-editing context menu.
//
// Replaces Qt 6.12+'s Basic/impl/TextEditingContextMenu (which opens as Popup.Window on
// non-Wayland platforms and is refused by LcnQt::guard [G1167]). Uses only plain
// LogosMenuItem items (zero T.Action shortcuts registered in QShortcutMap) and has zero
// external host dependencies so standalone Storybook and QML tests stay self-contained.
Menu {
    id: menu
    popupType: Popup.Item

    property Item editor: null

    readonly property bool isReadOnly: !editor || Boolean(editor.readOnly)
    readonly property bool isPassword: Boolean(editor)
        && editor.echoMode !== undefined
        && editor.echoMode !== TextInput.Normal
    readonly property bool hasSelection: Boolean(editor)
        && typeof editor.selectedText === "string"
        && editor.selectedText.length > 0
    readonly property bool hasText: Boolean(editor)
        && typeof editor.text === "string"
        && editor.text.length > 0

    padding: Theme.spacing.tiny

    background: Rectangle {
        implicitWidth: Theme.controls.menu.width
        color: Theme.controls.menu.background
        border.color: Theme.controls.menu.border
        border.width: Theme.controls.menu.borderWidth
        radius: Theme.controls.menu.radius
    }

    LogosMenuItem {
        objectName: "logosTextMenuUndo"
        text: qsTr("Undo")
        enabled: !menu.isReadOnly && Boolean(menu.editor) && Boolean(menu.editor.canUndo)
            && typeof menu.editor.undo === "function"
        onTriggered: {
            if (menu.editor && !menu.isReadOnly && typeof menu.editor.undo === "function")
                menu.editor.undo()
        }
    }

    LogosMenuItem {
        objectName: "logosTextMenuRedo"
        text: qsTr("Redo")
        enabled: !menu.isReadOnly && Boolean(menu.editor) && Boolean(menu.editor.canRedo)
            && typeof menu.editor.redo === "function"
        onTriggered: {
            if (menu.editor && !menu.isReadOnly && typeof menu.editor.redo === "function")
                menu.editor.redo()
        }
    }

    LogosMenuSeparator {}

    LogosMenuItem {
        objectName: "logosTextMenuCut"
        text: qsTr("Cut")
        enabled: !menu.isReadOnly && !menu.isPassword && menu.hasSelection
            && Boolean(menu.editor) && typeof menu.editor.cut === "function"
        onTriggered: {
            if (menu.editor && !menu.isReadOnly && !menu.isPassword && typeof menu.editor.cut === "function")
                menu.editor.cut()
        }
    }

    LogosMenuItem {
        objectName: "logosTextMenuCopy"
        text: qsTr("Copy")
        enabled: !menu.isPassword && menu.hasSelection
            && Boolean(menu.editor) && typeof menu.editor.copy === "function"
        onTriggered: {
            if (menu.editor && !menu.isPassword && typeof menu.editor.copy === "function")
                menu.editor.copy()
        }
    }

    LogosMenuItem {
        objectName: "logosTextMenuPaste"
        text: qsTr("Paste")
        enabled: !menu.isReadOnly && Boolean(menu.editor) && typeof menu.editor.paste === "function"
            && (menu.editor.canPaste === undefined || Boolean(menu.editor.canPaste))
        onTriggered: {
            if (menu.editor && !menu.isReadOnly && typeof menu.editor.paste === "function")
                menu.editor.paste()
        }
    }

    LogosMenuItem {
        objectName: "logosTextMenuDelete"
        text: qsTr("Delete")
        enabled: !menu.isReadOnly && menu.hasSelection
            && Boolean(menu.editor) && typeof menu.editor.remove === "function"
        onTriggered: {
            if (menu.editor && !menu.isReadOnly && typeof menu.editor.remove === "function")
                menu.editor.remove(menu.editor.selectionStart, menu.editor.selectionEnd)
        }
    }

    LogosMenuSeparator {}

    LogosMenuItem {
        objectName: "logosTextMenuSelectAll"
        text: qsTr("Select All")
        enabled: menu.hasText && Boolean(menu.editor) && typeof menu.editor.selectAll === "function"
        onTriggered: {
            if (menu.editor && typeof menu.editor.selectAll === "function")
                menu.editor.selectAll()
        }
    }
}
