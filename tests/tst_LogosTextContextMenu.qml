import QtQuick
import QtQuick.Controls
import QtTest

import Logos.Controls

// Verifies LogosTextContextMenu (Popup.Item, plain MenuItems with zero Action
// shortcuts, password & readOnly guards, null/teardown safety) and its
// attachment to LogosTextArea, LogosTextField (+ LogosSearchBar), LogosSpinBox,
// and editable LogosComboBox.
TestCase {
    id: root
    name: "LogosTextContextMenu"
    width: 800
    height: 480
    // Input reaches nothing in an invisible TestCase, the default.
    visible: true
    when: windowShown

    LogosTextArea {
        id: textArea
        x: 20; y: 20; width: 220; height: 70
        text: "hello area"
    }

    LogosTextField {
        id: textField
        x: 20; y: 110; width: 220
        text: "hello world"
    }

    LogosTextField {
        id: passwordField
        x: 20; y: 170; width: 220
        text: "s3cr3t"
        echoMode: TextInput.Password
    }

    LogosTextField {
        id: readOnlyField
        x: 20; y: 230; width: 220
        text: "readonly text"
        readOnly: true
    }

    LogosSearchBar {
        id: searchBar
        x: 20; y: 290; width: 220
        text: "query"
    }

    LogosSpinBox {
        id: spinBox
        x: 280; y: 20; width: 180
        from: 0; to: 999; value: 42
        editable: true
    }

    LogosComboBox {
        id: editableCombo
        x: 280; y: 110; width: 220
        editable: true
        model: ["Alpha", "Beta", "Gamma"]
    }

    LogosComboBox {
        id: readOnlyCombo
        x: 280; y: 170; width: 220
        editable: false
        model: ["One", "Two", "Three"]
    }

    LogosTextContextMenu {
        id: standaloneMenu
    }

    Component {
        id: dynamicInputComp
        TextInput {
            width: 120; height: 30
            text: "ephemeral"
        }
    }

    function findItem(menu, objName) {
        for (let i = 0; i < menu.count; ++i) {
            const it = menu.itemAt(i)
            if (it && it.objectName === objName)
                return it
        }
        return null
    }

    function itemEnabled(menu, objName) {
        const it = findItem(menu, objName)
        verify(it !== null, "missing menu item " + objName)
        return Boolean(it.enabled)
    }

    function triggerItem(menu, objName) {
        const it = findItem(menu, objName)
        verify(it !== null, "missing menu item " + objName)
        it.triggered()
    }

    function closeAllMenus() {
        const menus = [
            textArea.ContextMenu.menu,
            textField.textInput.ContextMenu.menu,
            passwordField.textInput.ContextMenu.menu,
            readOnlyField.textInput.ContextMenu.menu,
            searchBar.textInput.ContextMenu.menu,
            spinBox.contentItem.ContextMenu.menu,
            editableCombo.contentItem.ContextMenu.menu,
            readOnlyCombo.contentItem.ContextMenu.menu,
            standaloneMenu,
        ]
        for (let i = 0; i < menus.length; ++i) {
            if (menus[i])
                menus[i].close()
        }
    }

    function init() {
        closeAllMenus()
        textArea.text = "hello area"
        textArea.readOnly = false
        textField.text = "hello world"
        textField.readOnly = false
        textField.echoMode = TextInput.Normal
        passwordField.text = "s3cr3t"
        passwordField.echoMode = TextInput.Password
        readOnlyField.text = "readonly text"
        readOnlyField.readOnly = true
        searchBar.text = "query"
        spinBox.editable = true
        spinBox.value = 42
        editableCombo.editable = true
        editableCombo.currentIndex = 0
        editableCombo.editText = "Alpha"
        readOnlyCombo.editable = false
        readOnlyCombo.currentIndex = 0
        standaloneMenu.editor = null
        root.forceActiveFocus()
    }

    function cleanup() {
        closeAllMenus()
    }

    function test_all_controls_attach_popup_item_menu_without_actions() {
        const targets = [
            { name: "LogosTextArea", menu: textArea.ContextMenu.menu },
            { name: "LogosTextField", menu: textField.textInput.ContextMenu.menu },
            { name: "LogosSearchBar", menu: searchBar.textInput.ContextMenu.menu },
            { name: "LogosSpinBox", menu: spinBox.contentItem.ContextMenu.menu },
            { name: "LogosComboBox (editable)", menu: editableCombo.contentItem.ContextMenu.menu },
            { name: "LogosComboBox (non-editable)", menu: readOnlyCombo.contentItem.ContextMenu.menu },
        ]
        for (let i = 0; i < targets.length; ++i) {
            const m = targets[i].menu
            verify(m !== null && m !== undefined, targets[i].name + " must attach ContextMenu.menu")
            compare(m.popupType, Popup.Item, targets[i].name + " must use Popup.Item")
            verify(findItem(m, "logosTextMenuCut") !== null, targets[i].name + " missing Cut")
            verify(findItem(m, "logosTextMenuCopy") !== null, targets[i].name + " missing Copy")
            verify(findItem(m, "logosTextMenuPaste") !== null, targets[i].name + " missing Paste")
            verify(findItem(m, "logosTextMenuDelete") !== null, targets[i].name + " missing Delete")
            verify(findItem(m, "logosTextMenuSelectAll") !== null, targets[i].name + " missing Select All")
            // Plain MenuItems only: zero T.Action shortcuts registered in QShortcutMap.
            for (let j = 0; j < m.count; ++j) {
                const it = m.itemAt(j)
                if (it && it.action !== undefined)
                    compare(it.action, null, targets[i].name + " item " + j + " must not attach T.Action")
            }
        }
    }

    function test_right_click_opens_in_view_menu_on_editable_controls() {
        failOnWarning(/TypeError|ReferenceError|Binding loop/)

        // LogosTextArea
        const areaMenu = textArea.ContextMenu.menu
        mouseClick(textArea, textArea.width / 2, textArea.height / 2, Qt.RightButton)
        tryCompare(areaMenu, "opened", true)
        compare(areaMenu.popupType, Popup.Item)
        areaMenu.close()
        tryCompare(areaMenu, "opened", false)

        // LogosTextField (inner TextInput)
        const fieldMenu = textField.textInput.ContextMenu.menu
        mouseClick(textField.textInput, textField.textInput.width / 2, textField.textInput.height / 2, Qt.RightButton)
        tryCompare(fieldMenu, "opened", true)
        compare(fieldMenu.popupType, Popup.Item)
        fieldMenu.close()
        tryCompare(fieldMenu, "opened", false)

        // LogosSearchBar (inherits via inner LogosTextField)
        const searchMenu = searchBar.textInput.ContextMenu.menu
        mouseClick(searchBar.textInput, searchBar.textInput.width / 2, searchBar.textInput.height / 2, Qt.RightButton)
        tryCompare(searchMenu, "opened", true)
        compare(searchMenu.popupType, Popup.Item)
        searchMenu.close()
        tryCompare(searchMenu, "opened", false)

        // LogosSpinBox (editable=true and editable=false)
        const spinMenu = spinBox.contentItem.ContextMenu.menu
        mouseClick(spinBox.contentItem, spinBox.contentItem.width / 2, spinBox.contentItem.height / 2, Qt.RightButton)
        tryCompare(spinMenu, "opened", true)
        compare(spinMenu.popupType, Popup.Item)
        spinMenu.close()
        tryCompare(spinMenu, "opened", false)

        spinBox.editable = false
        mouseClick(spinBox.contentItem, spinBox.contentItem.width / 2, spinBox.contentItem.height / 2, Qt.RightButton)
        tryCompare(spinMenu, "opened", true)
        compare(spinMenu.popupType, Popup.Item)
        spinMenu.close()
        tryCompare(spinMenu, "opened", false)

        // LogosComboBox (editable=true)
        const comboMenu = editableCombo.contentItem.ContextMenu.menu
        mouseClick(editableCombo.contentItem, 30, editableCombo.contentItem.height / 2, Qt.RightButton)
        tryCompare(comboMenu, "opened", true)
        compare(comboMenu.popupType, Popup.Item)
        comboMenu.close()
        tryCompare(comboMenu, "opened", false)

        // LogosComboBox (editable=false): right-click does not open text editing menu.
        const roComboMenu = readOnlyCombo.contentItem.ContextMenu.menu
        mouseClick(readOnlyCombo, 30, readOnlyCombo.height / 2, Qt.RightButton)
        wait(80)
        verify(!roComboMenu.opened)
    }

    function test_text_field_edit_actions_and_undo_redo() {
        const menu = textField.textInput.ContextMenu.menu
        textField.textInput.forceActiveFocus()
        textField.textInput.select(0, 5)
        compare(textField.textInput.selectedText, "hello")

        verify(itemEnabled(menu, "logosTextMenuCopy"))
        verify(itemEnabled(menu, "logosTextMenuCut"))
        verify(itemEnabled(menu, "logosTextMenuDelete"))
        verify(itemEnabled(menu, "logosTextMenuSelectAll"))

        triggerItem(menu, "logosTextMenuCopy")
        triggerItem(menu, "logosTextMenuCut")
        compare(textField.text, " world")

        triggerItem(menu, "logosTextMenuPaste")
        compare(textField.text, "hello world")

        triggerItem(menu, "logosTextMenuSelectAll")
        compare(textField.textInput.selectedText, "hello world")
        triggerItem(menu, "logosTextMenuDelete")
        compare(textField.text, "")

        verify(itemEnabled(menu, "logosTextMenuUndo"))
        triggerItem(menu, "logosTextMenuUndo")
        compare(textField.text, "hello world")
        verify(itemEnabled(menu, "logosTextMenuRedo"))
        triggerItem(menu, "logosTextMenuRedo")
        compare(textField.text, "")
    }

    function test_text_area_edit_actions_and_read_only() {
        const menu = textArea.ContextMenu.menu
        textArea.forceActiveFocus()
        textArea.select(0, 5)

        triggerItem(menu, "logosTextMenuCut")
        compare(textArea.text, " area")
        triggerItem(menu, "logosTextMenuPaste")
        compare(textArea.text, "hello area")

        textArea.readOnly = true
        textArea.selectAll()
        verify(itemEnabled(menu, "logosTextMenuCopy"))
        verify(itemEnabled(menu, "logosTextMenuSelectAll"))
        verify(!itemEnabled(menu, "logosTextMenuCut"))
        verify(!itemEnabled(menu, "logosTextMenuPaste"))
        verify(!itemEnabled(menu, "logosTextMenuDelete"))
        verify(!itemEnabled(menu, "logosTextMenuUndo"))
        verify(!itemEnabled(menu, "logosTextMenuRedo"))
    }

    function test_password_mode_disables_and_blocks_cut_copy() {
        // Seed clipboard with known non-secret text first.
        const normalMenu = textField.textInput.ContextMenu.menu
        textField.text = "safe-clip"
        textField.textInput.forceActiveFocus()
        textField.textInput.selectAll()
        triggerItem(normalMenu, "logosTextMenuCopy")

        const secretMenu = passwordField.textInput.ContextMenu.menu
        const modes = [TextInput.Password, TextInput.PasswordEchoOnEdit, TextInput.NoEcho]
        for (let i = 0; i < modes.length; ++i) {
            passwordField.echoMode = modes[i]
            passwordField.text = "s3cr3t"
            passwordField.textInput.forceActiveFocus()
            passwordField.textInput.selectAll()

            verify(!itemEnabled(secretMenu, "logosTextMenuCut"), "Cut disabled for echoMode " + modes[i])
            verify(!itemEnabled(secretMenu, "logosTextMenuCopy"), "Copy disabled for echoMode " + modes[i])
            verify(itemEnabled(secretMenu, "logosTextMenuSelectAll"))
            verify(itemEnabled(secretMenu, "logosTextMenuDelete"))

            // Even programmatic triggering must not cut or overwrite clipboard.
            triggerItem(secretMenu, "logosTextMenuCopy")
            triggerItem(secretMenu, "logosTextMenuCut")
            compare(passwordField.text, "s3cr3t")
        }

        // Clipboard must still contain "safe-clip", never "s3cr3t".
        textField.text = ""
        textField.textInput.forceActiveFocus()
        triggerItem(normalMenu, "logosTextMenuPaste")
        compare(textField.text, "safe-clip")
    }

    function test_read_only_field_and_spinbox_disable_mutating_actions() {
        const roMenu = readOnlyField.textInput.ContextMenu.menu
        readOnlyField.textInput.forceActiveFocus()
        readOnlyField.textInput.selectAll()
        verify(itemEnabled(roMenu, "logosTextMenuCopy"))
        verify(itemEnabled(roMenu, "logosTextMenuSelectAll"))
        verify(!itemEnabled(roMenu, "logosTextMenuCut"))
        verify(!itemEnabled(roMenu, "logosTextMenuPaste"))
        verify(!itemEnabled(roMenu, "logosTextMenuDelete"))
        verify(!itemEnabled(roMenu, "logosTextMenuUndo"))
        verify(!itemEnabled(roMenu, "logosTextMenuRedo"))
        // Programmatic trigger must not mutate read-only text.
        triggerItem(roMenu, "logosTextMenuDelete")
        compare(readOnlyField.text, "readonly text")

        // Non-editable LogosSpinBox sets contentItem.readOnly = true.
        spinBox.editable = false
        const spinMenu = spinBox.contentItem.ContextMenu.menu
        spinBox.contentItem.forceActiveFocus()
        spinBox.contentItem.selectAll()
        verify(itemEnabled(spinMenu, "logosTextMenuCopy"))
        verify(itemEnabled(spinMenu, "logosTextMenuSelectAll"))
        verify(!itemEnabled(spinMenu, "logosTextMenuCut"))
        verify(!itemEnabled(spinMenu, "logosTextMenuPaste"))
        verify(!itemEnabled(spinMenu, "logosTextMenuDelete"))
    }

    function test_editable_combobox_edit_actions_mutate_edit_text() {
        const comboMenu = editableCombo.contentItem.ContextMenu.menu
        editableCombo.contentItem.forceActiveFocus()
        editableCombo.contentItem.select(0, 2)
        compare(editableCombo.contentItem.selectedText, "Al")

        triggerItem(comboMenu, "logosTextMenuCut")
        compare(editableCombo.editText, "pha")
        triggerItem(comboMenu, "logosTextMenuPaste")
        compare(editableCombo.editText, "Alpha")

        triggerItem(comboMenu, "logosTextMenuSelectAll")
        triggerItem(comboMenu, "logosTextMenuDelete")
        compare(editableCombo.editText, "")
    }

    function test_null_and_destroyed_editor_teardown_is_warning_free() {
        failOnWarning(/TypeError|ReferenceError|Binding loop/)

        // Default editor: null
        compare(standaloneMenu.editor, null)
        const allItems = [
            "logosTextMenuUndo", "logosTextMenuRedo", "logosTextMenuCut",
            "logosTextMenuCopy", "logosTextMenuPaste", "logosTextMenuDelete",
            "logosTextMenuSelectAll",
        ]
        for (let i = 0; i < allItems.length; ++i) {
            verify(!itemEnabled(standaloneMenu, allItems[i]))
            triggerItem(standaloneMenu, allItems[i])
        }

        // Dynamic editor destroyed while referenced by standaloneMenu
        const dyn = dynamicInputComp.createObject(root)
        verify(dyn !== null)
        standaloneMenu.editor = dyn
        verify(itemEnabled(standaloneMenu, "logosTextMenuSelectAll"))
        dyn.destroy()
        tryCompare(standaloneMenu, "editor", null)
        for (let i = 0; i < allItems.length; ++i) {
            verify(!itemEnabled(standaloneMenu, allItems[i]))
            triggerItem(standaloneMenu, allItems[i])
        }
    }
}
