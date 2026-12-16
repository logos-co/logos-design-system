import QtQuick
import QtTest

import Logos.Theme
import Logos.Controls
import LogosTests

// Each styled control draws with its kind's keys (docs/themes.md, Component
// styles). test.controls (tests/fixtures/themes) gives every key but the
// button's a value of its own, so a part drawn from the wrong key, or
// straight from the palette, shows. LogosButton has its own tests.
TestCase {
    id: tc
    name: "ControlStyles"
    width: 600
    height: 400
    visible: true
    when: windowShown

    function init() {
        verify(ThemeManager.select("test.controls"))
    }
    function cleanup() {
        ThemeManager.select("dark")
    }

    function same(actual, expected, what) {
        verify(Qt.colorEqual(actual, expected), (what || "") + ": " + actual + " is not " + expected)
    }
    function make(comp, props) {
        const item = createTemporaryObject(comp, tc, props || {})
        verify(item)
        return item
    }

    // The fixture sets every key, and each to a colour unlike Dark's.
    function test_the_fixture_sets_every_key() {
        const theme = ThemeRegistry.componentsOf("test.controls")
        for (const d of ThemeTestHelper.componentDefaults()) {
            if (d.kind === "button")
                continue
            const at = d.kind + "." + (d.variant ? d.variant + "." : "") + d.key
            const group = d.variant ? theme[d.kind][d.variant] : theme[d.kind]
            verify(group && group[d.key] !== undefined, at + " isn't in test.controls")
            // As strings: a colour read off a property follows it.
            const token = "" + (d.variant ? Theme.controls[d.kind][d.variant][d.key] : Theme.controls[d.kind][d.key])
            if (d.type === "colour") {
                ThemeManager.select("dark")
                const dark = "" + (d.variant ? Theme.controls[d.kind][d.variant][d.key] : Theme.controls[d.kind][d.key])
                ThemeManager.select("test.controls")
                verify(!Qt.colorEqual(token, dark), at + " is Dark's own")
            }
        }
    }

    Component { id: iconButtonComp; LogosIconButton { iconSource: "qrc:/test-icon.png" } }
    Component { id: copyButtonComp; LogosCopyButton { value: "x" } }
    Component { id: infoButtonComp; LogosInfoButton { text: "Help" } }
    Component { id: paginatorComp; LogosPaginator { width: 500; totalCount: 200 } }

    function test_icon_button() {
        const t = Theme.controls.iconButton
        const b = make(iconButtonComp)
        same(b.backgroundItem.color, t.background, "background")
        same(b._backgroundColor(true, false, true, false), t.backgroundHover, "hover")
        same(b._backgroundColor(true, true, false, false), t.backgroundPressed, "pressed")
        compare(b.backgroundItem.radius, t.radius)
        compare(b.backgroundItem.border.width, t.borderWidth)
        same(b.backgroundItem.border.color, t.border, "border")
        same(b.iconColor, t.icon, "icon")
        b.forceActiveFocus()
        same(b.backgroundItem.border.color, t.borderActive, "active border")
        const flat = make(iconButtonComp, { flat: true })
        same(flat.iconColor, t.flat.icon, "flat icon")
    }

    function test_copy_button() {
        const t = Theme.controls.iconButton.flat
        const b = make(copyButtonComp)
        same(b.iconColor, t.icon, "icon")
        b.forceActiveFocus()
        same(b.iconColor, t.iconActive, "active icon")
    }

    function test_info_button() {
        const t = Theme.controls.iconButton.info
        const b = make(infoButtonComp)
        same(b.ringItem.border.color, t.border, "ring")
        same(b.glyphItem.color, t.icon, "glyph")
        mouseMove(b, b.width / 2, b.height / 2)
        tryVerify(() => Qt.colorEqual(b.ringItem.border.color, t.borderActive), 1000, "active ring")
        tryVerify(() => Qt.colorEqual(b.glyphItem.color, t.iconActive), 1000, "active glyph")
        mouseMove(tc, tc.width - 1, tc.height - 1)
    }

    function test_paginator_arrows() {
        const t = Theme.controls.iconButton
        const p = make(paginatorComp)
        for (const arrow of [p.firstButton, p.prevButton, p.nextButton, p.lastButton]) {
            same(arrow.iconColor, t.paginator.icon, "arrow icon")
            compare(arrow.background.radius, t.paginator.radius)
            same(arrow.background.border.color, t.borderActive, "arrow focus ring")
        }
    }

    Component { id: toolButtonComp; LogosToolButton { text: "Tool"; hoverEnabled: true } }

    function test_tool_button() {
        const t = Theme.controls.toolButton
        const b = make(toolButtonComp)
        same(b.labelItem.color, t.text, "text")
        same(b.backgroundItem.color, t.background, "background")
        same(b.hoverColor, t.backgroundHover, "hover")
        same(b.pressedColor, t.backgroundPressed, "pressed")
        compare(b.backgroundItem.radius, t.radius)
        same(b.backgroundItem.border.color, t.borderFocus, "focus ring")
        mouseMove(b, b.width / 2, b.height / 2)
        tryVerify(() => Qt.colorEqual(b.backgroundItem.color, t.backgroundHover), 1000, "hovered")
        mouseMove(tc, tc.width - 1, tc.height - 1)
    }

    Component { id: textFieldComp; LogosTextField { placeholderText: "Name" } }
    Component { id: textAreaComp; LogosTextArea { placeholderText: "Notes" } }
    Component { id: spinBoxComp; LogosSpinBox { value: 3 } }

    function test_text_field() {
        const t = Theme.controls.field
        const f = make(textFieldComp)
        same(f.backgroundItem.color, t.background, "background")
        same(f.backgroundItem.border.color, t.border, "border")
        compare(f.backgroundItem.radius, t.radius)
        compare(f.backgroundItem.border.width, t.borderWidth)
        same(f.placeholderItem.color, t.placeholder, "placeholder")
        same(f.textInput.color, t.text, "text")
        f.forceActiveFocus()
        same(f.backgroundItem.border.color, t.borderFocus, "focused")
    }

    function test_text_area() {
        const t = Theme.controls.field
        const a = make(textAreaComp)
        same(a.backgroundItem.color, t.background, "background")
        same(a.backgroundItem.border.color, t.textArea.border, "border")
        compare(a.backgroundItem.radius, t.radius)
        compare(a.backgroundItem.border.width, t.borderWidth)
        same(a.color, t.text, "text")
        same(a.placeholderTextColor, t.placeholder, "placeholder")
        a.forceActiveFocus()
        same(a.backgroundItem.border.color, t.textArea.borderFocus, "focused")
    }

    function test_spin_box() {
        const t = Theme.controls.field
        const s = make(spinBoxComp)
        same(s.backgroundItem.color, t.background, "background")
        same(s.backgroundItem.border.color, t.spinBox.border, "border")
        compare(s.backgroundItem.radius, t.radius)
        compare(s.backgroundItem.border.width, t.borderWidth)
        same(s.contentLabel.color, t.text, "value")
        for (const button of [s.up.indicator, s.down.indicator]) {
            same(button.color, t.spinBox.button, "button")
            compare(button.radius, t.radius)
            same(button.children[0].color, t.text, "button glyph")
        }
        mousePress(s.up.indicator)
        same(s.up.indicator.color, t.spinBox.buttonPressed, "pressed")
        mouseRelease(s.up.indicator)
        s.contentLabel.forceActiveFocus()
        same(s.backgroundItem.border.color, t.borderFocus, "focused")
    }

    Component { id: searchComp; LogosSearchBar { width: 300 } }

    function test_search_bar() {
        const t = Theme.controls.search
        const s = make(searchComp)
        same(s.background.color, t.background, "background")
        same(s.background.border.color, t.border, "border")
        compare(s.background.radius, t.radius)
        compare(s.background.border.width, t.borderWidth)
        same(s.iconItem.children[1].colorizationColor, t.icon, "magnifier")
        same(s.clearItem.iconColor, t.icon, "clear")
        same(s.textInput.color, t.text, "text")
        same(s.fieldItem.placeholderItem.color, t.placeholder, "placeholder")
        s.textInput.forceActiveFocus()
        same(s.background.border.color, t.borderFocus, "focused")
    }

    Component { id: comboComp; LogosComboBox { model: ["One", "Two"] } }
    Component { id: emptyComboComp; LogosComboBox { model: ["One"]; currentIndex: -1; placeholderText: "Pick" } }

    function test_combo_box() {
        const t = Theme.controls.combo
        const c = make(comboComp)
        same(c.backgroundItem.color, t.background, "background")
        same(c.backgroundItem.border.color, t.border, "border")
        compare(c.backgroundItem.radius, t.radius)
        compare(c.backgroundItem.border.width, t.borderWidth)
        same(c.contentLabel.color, t.text, "text")
        mousePress(c)
        same(c.backgroundItem.color, t.backgroundPressed, "pressed")
        mouseRelease(c)
        c.popup.close()
        const focused = make(comboComp)
        focused.forceActiveFocus(Qt.TabFocusReason)
        same(focused.backgroundItem.border.color, t.borderFocus, "focused")
        const empty = make(emptyComboComp)
        same(empty.contentLabel.color, t.placeholder, "placeholder")
    }
}
