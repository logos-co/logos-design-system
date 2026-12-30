import QtQuick
import QtTest

import Logos.Theme
import Logos.Controls
import Logos.Layouts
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

    // `switch`'s keys are in Theme.controls.toggle, a name JavaScript reserves.
    function valueIn(d) {
        const group = Theme.controls[d.kind === "switch" ? "toggle" : d.kind]
        return d.variant ? group[d.variant][d.key] : group[d.key]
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
            const token = "" + valueIn(d)
            if (d.type === "colour") {
                ThemeManager.select("dark")
                const dark = "" + valueIn(d)
                ThemeManager.select("test.controls")
                verify(!Qt.colorEqual(token, dark), at + " is Dark's own")
            }
        }
    }

    Component { id: iconButtonComp; LogosIconButton { iconSource: "qrc:/test-icon.png" } }
    Component { id: copyButtonComp; LogosCopyButton { value: "x" } }
    Component { id: infoButtonComp; LogosInfoButton { text: "Help" } }
    Component { id: paginatorComp; LogosPaginator { width: 560; totalCount: 200; pageSizeOptions: [10, 20] } }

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

    Component { id: invalidFieldComp; LogosTextField { validator: IntValidator { bottom: 0 } } }

    // Without outlines (test.outlineless), focus and invalid input still show,
    // at the usual outline's width.
    function test_focus_shows_without_an_outline() {
        verify(ThemeManager.select("test.outlineless"))
        const w = Theme.size.borderWidth
        verify(w > 0)
        const field = make(textFieldComp)
        compare(field.backgroundItem.border.width, 0)
        field.forceActiveFocus()
        compare(field.backgroundItem.border.width, w)
        same(field.backgroundItem.border.color, Theme.controls.field.borderFocus, "field focus")
        const invalid = make(invalidFieldComp)
        invalid.textInput.text = "-"
        compare(invalid.backgroundItem.border.width, w)
        same(invalid.backgroundItem.border.color, Theme.palette.error, "invalid")
        const area = make(textAreaComp)
        compare(area.backgroundItem.border.width, 0)
        area.forceActiveFocus()
        compare(area.backgroundItem.border.width, w)
        const spin = make(spinBoxComp)
        compare(spin.backgroundItem.border.width, 0)
        spin.contentLabel.forceActiveFocus()
        compare(spin.backgroundItem.border.width, w)
        const search = make(searchComp)
        compare(search.background.border.width, 0)
        search.textInput.forceActiveFocus()
        compare(search.background.border.width, w)
        const combo = make(comboComp)
        compare(combo.backgroundItem.border.width, 0)
        combo.forceActiveFocus(Qt.TabFocusReason)
        verify(combo.visualFocus)
        compare(combo.backgroundItem.border.width, w)
        const icon = make(iconButtonComp)
        compare(icon.backgroundItem.border.width, 0)
        icon.forceActiveFocus()
        compare(icon.backgroundItem.border.width, w)
        same(icon.backgroundItem.border.color, Theme.controls.iconButton.borderActive, "icon button ring")
        // With none chosen, the segmented control's outline is its ring.
        const seg = make(segmentedComp, { currentIndex: -1 })
        compare(seg.containerItem.border.width, 0)
        seg.forceActiveFocus(Qt.TabFocusReason)
        verify(seg.visualFocus)
        compare(seg.containerItem.border.width, w)
        same(seg.containerItem.border.color, Theme.controls.segmented.borderFocus, "segmented ring")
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

    function test_paginator() {
        const t = Theme.controls.iconButton.paginator
        const p = make(paginatorComp)
        for (const arrow of [p.firstButton, p.prevButton, p.nextButton, p.lastButton]) {
            same(arrow.iconColor, t.icon, "arrow icon")
            compare(arrow.background.radius, t.radius)
            same(arrow.background.border.color, t.borderActive, "arrow focus ring")
        }
        const current = p.pageCells.itemAt(0)
        const cell = p.pageCells.itemAt(1)
        verify(current.isCurrent && !cell.isCurrent)
        same(current.background.color, t.backgroundCurrent, "current cell")
        same(current.contentItem.color, t.textCurrent, "current number")
        same(cell.background.color, t.background, "cell")
        same(cell.background.border.color, t.border, "cell border")
        compare(cell.background.border.width, t.borderWidth)
        compare(cell.background.radius, t.radius)
        same(cell.contentItem.color, t.text, "number")
        mousePress(cell)
        same(cell.background.color, t.backgroundPressed, "pressed cell")
        mouseRelease(cell)

        const picker = p.pageSizeSelector
        verify(picker.visible)
        same(picker.background.color, t.background, "picker")
        same(picker.background.border.color, t.border, "picker border")
        compare(picker.background.border.width, t.borderWidth)
        compare(picker.background.radius, t.radius)
        same(picker.textColor, t.text, "picker text")

        const focused = make(paginatorComp).pageCells.itemAt(1)
        focused.forceActiveFocus(Qt.TabFocusReason)
        verify(focused.visualFocus)
        same(focused.background.border.color, t.borderActive, "cell focus ring")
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
            same(button.children[0].color, t.spinBox.buttonText, "button glyph")
        }
        mousePress(s.up.indicator)
        same(s.up.indicator.color, t.spinBox.buttonPressed, "pressed")
        mouseRelease(s.up.indicator)
        s.contentLabel.forceActiveFocus()
        same(s.backgroundItem.border.color, t.borderFocus, "focused")
    }

    Component { id: searchComp; LogosSearchBar { width: 300 } }
    Component { id: flatSearchComp; LogosSearchBar { width: 300; flat: true; text: "x" } }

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

    // A flat one has no fill: its own colours, judged on what's under it.
    function test_flat_search_bar() {
        const t = Theme.controls.search.flat
        const s = make(flatSearchComp)
        verify(!s.background.visible)
        same(s.iconItem.children[1].colorizationColor, t.icon, "magnifier")
        same(s.clearItem.iconColor, t.icon, "clear")
        same(s.textInput.color, t.text, "text")
        same(s.fieldItem.placeholderTextColor, t.placeholder, "placeholder")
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

    Component { id: checkboxComp; LogosCheckbox { text: "Agree" } }
    Component { id: radioComp; LogosRadioButton { text: "One" } }
    Component { id: switchComp; LogosSwitch { text: "On" } }

    function test_checkbox() {
        const t = Theme.controls.checkbox
        const c = make(checkboxComp)
        const box = c.indicatorItem
        same(box.color, t.background, "background")
        same(box.border.color, t.border, "border")
        compare(box.border.width, t.borderWidth)
        compare(box.radius, t.radius)
        compare(c.focusRingItem.radius, t.radius)
        same(c.focusRingItem.border.color, t.borderFocus, "focus ring")
        same(c.labelItem.color, t.text, "text")
        same(c.checkmarkColor, t.mark, "mark")
        c.checked = true
        same(box.color, t.backgroundChecked, "checked")
    }

    function test_radio() {
        const t = Theme.controls.radio
        const r = make(radioComp)
        const circle = r.indicatorItem
        same(circle.color, t.background, "background")
        same(circle.border.color, t.border, "border")
        compare(circle.border.width, t.borderWidth)
        same(r.focusRingItem.border.color, t.borderFocus, "focus ring")
        same(r.labelItem.color, t.text, "text")
        r.checked = true
        same(circle.border.color, t.mark, "checked ring")
        same(circle.children[0].color, t.mark, "dot")
    }

    function test_switch() {
        const t = Theme.controls.toggle
        const s = make(switchComp)
        const track = s.indicatorItem
        same(track.color, t.track, "track")
        same(track.border.color, t.border, "border")
        compare(track.border.width, t.borderWidth)
        compare(track.radius, Math.min(track.height / 2, t.radius))
        compare(s.handleItem.radius, Math.min(s.handleItem.height / 2, t.radius))
        same(s.handleItem.color, t.handle, "handle")
        same(s.focusRingItem.border.color, t.borderFocus, "focus ring")
        same(s.labelItem.color, t.text, "text")
        s.checked = true
        tryVerify(() => Qt.colorEqual(track.color, t.trackChecked), 1000, "checked track")
        same(s.handleItem.color, t.handleChecked, "checked handle")
        compare(track.slot, "primary", "a theme's gradient would still paint it")
    }

    Component { id: sliderComp; LogosSlider { value: 0.5 } }
    Component { id: progressComp; LogosProgressBar { value: 0.5 } }

    function test_slider() {
        const t = Theme.controls.slider
        const s = make(sliderComp)
        same(s.trackItem.color, t.track, "track")
        compare(s.trackItem.radius, t.radius)
        same(s.fillItem.color, t.fill, "fill")
        compare(s.fillItem.radius, t.radius)
        compare(s.fillItem.slot, "primary")
        same(s.handleItem.color, t.handle, "handle")
        same(s.handleItem.border.color, t.handleBorder, "handle border")
        mousePress(s.handleItem)
        same(s.handleItem.color, t.handlePressed, "pressed")
        mouseRelease(s.handleItem)
        const focused = make(sliderComp)
        focused.forceActiveFocus(Qt.TabFocusReason)
        same(focused.handleItem.border.color, t.borderFocus, "focused")
    }

    function test_progress_bar() {
        const t = Theme.controls.progressBar
        const p = make(progressComp)
        same(p.backgroundItem.color, t.track, "track")
        same(p.fillItem.color, t.fill, "fill")
        compare(p.fillItem.slot, "primary")
        compare(p.trackRadius, Math.min(p.height / 2, t.radius))
        compare(p.fillRadius, Math.min(p.height / 2, t.radius))
    }

    Component { id: segmentedComp; LogosSegmentedControl { model: ["One", "Two"] } }

    function test_segmented() {
        const t = Theme.controls.segmented
        const s = make(segmentedComp)
        same(s.containerItem.color, t.background, "background")
        same(s.containerItem.border.color, t.border, "border")
        compare(s.containerItem.border.width, t.borderWidth)
        compare(s.containerItem.radius, t.radius)
        same(s.pillItem.color, t.backgroundChecked, "pill")
        compare(s.pillItem.radius, t.radius)
        same(s.pillItem.border.color, t.borderFocus, "pill focus ring")
        const labels = findChildren(s, "labelItem")
        verify(labels.length === 2)
        same(labels[0].labelItem.color, t.textChecked, "chosen")
        same(labels[1].labelItem.color, t.text, "other")
        labels[1].hoverEnabled = true
        mouseMove(labels[1], labels[1].width / 2, labels[1].height / 2)
        tryVerify(() => labels[1].hovered)
        same(labels[1].labelItem.color, t.textHover, "hovered, on the background")
        mouseMove(tc, tc.width - 1, tc.height - 1)
    }

    // Children of `item` with a `name` property, in order.
    function findChildren(item, name) {
        let out = []
        for (let i = 0; i < item.children.length; ++i) {
            const c = item.children[i]
            if (c[name] !== undefined)
                out.push(c)
            out = out.concat(findChildren(c, name))
        }
        return out
    }

    Component {
        id: tabBarComp
        LogosTabBar {
            width: 400
            LogosTabButton { text: "One" }
            LogosTabButton { text: "Two" }
        }
    }

    function test_tabs() {
        const t = Theme.controls.tab
        const bar = make(tabBarComp)
        same(bar.indicatorItem.color, t.indicator, "indicator")
        same(bar.trackItem.color, t.track, "track")
        const chosen = bar.itemAt(0), other = bar.itemAt(1)
        same(chosen.labelItem.color, t.textChecked, "checked")
        same(other.labelItem.color, t.text, "text")
        other.forceActiveFocus(Qt.TabFocusReason)
        same(other.underlineItem.color, t.borderFocus, "focus underline")
    }

    Component {
        id: browserTabBarComp
        LogosBrowserTabBar {
            width: 700
            LogosBrowserTab { text: "One"; current: true }
            LogosBrowserTab { text: "Two" }
        }
    }

    function test_browser_tabs() {
        const t = Theme.controls.browserTab
        const bar = make(browserTabBarComp)
        same(bar.background.color, t.background, "bar")
        same(bar.lineItem.color, t.border, "line")
        const [current, other] = Array.from(bar.tabs).filter(item => item instanceof LogosBrowserTab)
        same(current.backgroundItem.color, t.backgroundCurrent, "current")
        same(current.indicatorItem.color, t.indicator, "the current tab's line")
        compare(current.indicatorItem.height, t.indicatorHeight)
        same(current.labelItem.color, t.textCurrent, "current title")
        same(other.backgroundItem.color, "transparent", "at rest")
        same(other.labelItem.color, t.text, "title")
        same(other.closeItem.iconItem.color, t.text, "close")
        same(bar.newTabItem.contentItem.color, t.text, "new tab")
        other.forceActiveFocus(Qt.TabFocusReason)
        verify(other.focusRingItem.visible)
        same(other.focusRingItem.border.color, t.borderFocus, "focus ring")
        mouseMove(other, 40, 15)
        tryVerify(() => Qt.colorEqual(other.backgroundItem.color, t.backgroundHover), 1000, "hovered")
        same(other.labelItem.color, t.text, "title of a hovered tab")
        same(other.closeItem.iconItem.color, t.text, "close in a hovered tab")
        // Over the ×, which takes the hover, the tab still shows its own.
        mouseMove(current.closeItem, 13, 13)
        tryVerify(() => Qt.colorEqual(current.closeItem.iconItem.color, t.textHover), 1000, "hovered close")
        same(current.closeItem.fillItem.color, t.backgroundHover, "hovered close fill")
        same(current.backgroundItem.color, t.backgroundCurrent, "current, hovered")
        mouseMove(other.closeItem, 13, 13)
        tryVerify(() => Qt.colorEqual(other.closeItem.iconItem.color, t.textHover), 1000, "the other's close")
        same(other.backgroundItem.color, t.backgroundHover, "its tab")
        mouseMove(bar.newTabItem, 13, 13)
        tryVerify(() => Qt.colorEqual(bar.newTabItem.background.color, t.backgroundHover), 1000, "hovered +")
        same(bar.newTabItem.contentItem.color, t.textHover, "hovered + glyph")
        mouseMove(tc, tc.width - 1, tc.height - 1)
    }

    Component { id: delegateComp; LogosItemDelegate { text: "Row"; width: 200 } }
    Component {
        id: listRowComp
        LogosListRow {
            width: 360; title: "Ana"; subtitle: "Weekly sync"; caption: "Bring screenshots."
            value: "3"; showChevron: true; iconSource: "qrc:/test-icon.png"; showSeparator: true
        }
    }

    function test_item_delegate() {
        const t = Theme.controls.listItem
        const r = make(delegateComp)
        same(r.backgroundItem.color, t.background, "background")
        same(r.hoverColor, t.backgroundHover, "hover")
        same(r.pressedColor, t.backgroundPressed, "pressed")
        same(r.highlightColor, t.backgroundSelected, "selected")
        compare(r.radius, t.radius)
        same(r.labelItem.color, t.text, "text")
        r.highlighted = true
        same(r.backgroundItem.color, t.backgroundSelected, "highlighted")
    }

    function test_list_row() {
        const t = Theme.controls.listItem
        const r = make(listRowComp)
        same(r.backgroundItem.color, t.background, "background")
        compare(r.backgroundItem.radius, t.radius)
        same(r.titleItem.color, t.text, "title")
        same(r.subtitleItem.color, t.textSecondary, "subtitle")
        same(r.valueItem.color, t.textSecondary, "value")
        same(r.chevronItem.color, t.textSecondary, "chevron")
        same(r.captionItem.color, t.textTertiary, "caption")
        same(r.separatorItem.color, t.separator, "separator")
        r.selected = true
        same(r.backgroundItem.color, t.backgroundSelected, "selected")
        r.selected = false
        r.forceActiveFocus(Qt.TabFocusReason)
        same(r.backgroundItem.color, t.backgroundHover, "focused")
        mousePress(r)
        same(r.backgroundItem.color, t.backgroundPressed, "pressed")
        mouseRelease(r)
    }

    Component {
        id: menuComp
        LogosMenu {
            LogosMenuItem { text: "One" }
            LogosMenuItem { text: "Two" }
        }
    }

    function test_menu() {
        const t = Theme.controls.menu
        const m = make(menuComp)
        same(m.backgroundItem.color, t.background, "background")
        same(m.backgroundItem.border.color, t.border, "border")
        compare(m.backgroundItem.border.width, t.borderWidth)
        compare(m.backgroundItem.radius, t.radius)
        same(m.handleItem.color, t.handle, "handle")
        const item = m.itemAt(0)
        same(item.labelItem.color, t.text, "text")
        same(item.highlightColor, t.backgroundHover, "highlight")
        compare(item.backgroundItem.radius, t.radius)
        same(item.backgroundItem.border.color, t.borderFocus, "focus ring")
    }

    function test_combo_list_is_a_menu() {
        const t = Theme.controls.menu
        const c = make(comboComp)
        const bg = c.popupItem.background
        same(bg.color, t.background, "background")
        same(bg.border.color, t.border, "border")
        compare(bg.border.width, t.borderWidth)
        compare(bg.radius, t.radius)
        same(c.popupHandleItem.color, t.handle, "handle")
        c.popup.open()
        tryVerify(() => c.popupListView.itemAtIndex(0) !== null)
        const entry = c.popupListView.itemAtIndex(0)
        same(entry.contentItem.color, t.text, "entry text")
        entry.highlighted = true
        same(entry.background.color, t.backgroundHover, "highlighted entry")
        c.popup.close()
    }

    ListModel {
        id: peopleModel
        ListElement { name: "Ana"; role_: "Design" }
        ListElement { name: "Ben"; role_: "Code" }
    }
    Component {
        id: tableComp
        LogosTable {
            width: 400; height: 300
            model: peopleModel
            selectionMode: LogosTable.Multi
            columns: [
                LogosTableColumn { title: "Name"; role: "name"; minWidth: 100; fillWidth: true },
                LogosTableColumn { title: "Role"; role: "role_"; minWidth: 100 }
            ]
        }
    }

    // Items under `item` for which `pred` holds, depth first.
    function findAll(item, pred) {
        let out = []
        for (let i = 0; i < item.children.length; ++i) {
            const c = item.children[i]
            if (pred(c))
                out.push(c)
            out = out.concat(findAll(c, pred))
        }
        return out
    }

    function test_table() {
        const t = Theme.controls.table
        const table = make(tableComp)
        const isText = i => i.text !== undefined && i.elide !== undefined
        const headerTexts = findAll(table.headerItem, i => isText(i) && (i.text === "Name" || i.text === "Role"))
        compare(headerTexts.length, 2)
        same(headerTexts[0].color, t.headerText, "header text")
        // The header's row of cells, each with its fill first.
        const cells = []
        for (const cell of table.headerItem.children[0].children)
            if (cell.children.length > 0 && cell.children[0].color !== undefined)
                cells.push(cell.children[0])
        // Name, Role and the selection column.
        compare(cells.length, 3, "the header's cells")
        for (const cell of cells)
            same(cell.color, t.headerBackground, "header cell")
        tryVerify(() => table.view.itemAtIndex(0) !== null)
        // The default row, inside the list's delegate.
        const row = findAll(table.view.itemAtIndex(0), i => i.capturedRowIndex !== undefined)[0]
        verify(row)
        const body = findAll(row, i => isText(i) && i.text === "Ana")
        compare(body.length, 1)
        same(body[0].color, t.text, "text")
        // The row's own rectangles: its fill under touch, and the line under it.
        const rects = []
        for (const child of row.children)
            if (child.color !== undefined && child.border !== undefined)
                rects.push(child)
        compare(rects.length, 2)
        same(rects[1].color, t.grid, "grid")
        table.selectedIndices = [0]
        same(rects[0].color, t.backgroundSelected, "selected")
    }

    Component { id: frameComp; LogosFrame { width: 100; height: 60 } }
    Component { id: groupBoxComp; LogosGroupBox { title: "Group"; width: 100; height: 60 } }
    Component { id: tileComp; LogosTile { label: "App"; interactive: true } }
    Component { id: statCardComp; LogosStatCard { label: "Peers"; value: "12"; caption: "now"; interactive: true } }

    // A card's shadow is a layer on its background, only while it shows.
    function checkShadow(background, style, what) {
        verify(background.layer.enabled, what + ": a shadow")
        const effects = findAll(background.parent, i => i.shadowEnabled === true)
        verify(effects.length > 0, what + ": the shadow's effect")
        same(effects[0].shadowColor, style.shadow, what + " shadow")
        compare(effects[0].blurMax, style.shadowBlur, what + " blur")
        compare(effects[0].shadowVerticalOffset, style.shadowOffset, what + " offset")
    }

    function test_frame() {
        const t = Theme.controls.card
        const f = make(frameComp)
        same(f.backgroundItem.color, t.background, "background")
        same(f.backgroundItem.border.color, t.border, "border")
        compare(f.backgroundItem.border.width, t.borderWidth)
        compare(f.backgroundItem.radius, t.radius)
        checkShadow(f.backgroundItem, t, "frame")
        ThemeManager.select("dark")
        verify(!f.backgroundItem.layer.enabled, "no shadow, no layer")
    }

    function test_group_box() {
        const t = Theme.controls.card
        const g = make(groupBoxComp)
        same(g.backgroundItem.color, t.groupBox.background, "background")
        same(g.backgroundItem.border.color, t.groupBox.border, "border")
        compare(g.backgroundItem.border.width, t.borderWidth)
        compare(g.backgroundItem.radius, t.radius)
        same(g.labelItem.color, t.groupBox.text, "title")
    }

    function test_tile() {
        const t = Theme.controls.card.tile
        const tile = make(tileComp)
        same(tile.plateItem.color, t.background, "background")
        same(tile.plateItem.border.color, t.border, "border")
        compare(tile.plateItem.border.width, Theme.controls.card.borderWidth)
        compare(tile.plateItem.radius, t.radius)
        same(tile.monogramItem.color, t.text, "monogram")
        checkShadow(tile.plateItem, t, "tile")
        // With artwork the plate shows its states.
        tile.source = "qrc:/test-icon.png"
        tryVerify(() => tile.hasArtwork, 2000, "the artwork loads")
        // Its colours animate.
        const settles = (get, want, what) => tryVerify(() => Qt.colorEqual(get(), want), 1000, what)
        tile.highlighted = true
        settles(() => tile.plateItem.color, t.backgroundHover, "hovered")
        settles(() => tile.plateItem.border.color, t.borderHover, "hovered border")
        tile.highlighted = false
        mousePress(tile)
        settles(() => tile.plateItem.color, t.backgroundPressed, "pressed")
        settles(() => tile.plateItem.border.color, t.borderPressed, "pressed border")
        mouseRelease(tile)
    }

    function test_stat_card() {
        const t = Theme.controls.card.statCard
        const c = make(statCardComp)
        same(c.backgroundItem.color, t.background, "background")
        same(c.backgroundItem.border.color, t.border, "border")
        compare(c.backgroundItem.radius, t.radius)
        same(c.valueItem.color, t.text, "value")
        same(c.labelItem.color, t.textSecondary, "label")
        same(c.captionItem.color, t.textTertiary, "caption")
        checkShadow(c.backgroundItem, t, "stat card")
        mouseMove(c, c.width / 2, c.height / 2)
        tryVerify(() => Qt.colorEqual(c.backgroundItem.color, t.backgroundHover), 1000, "hovered")
        mousePress(c)
        tryVerify(() => Qt.colorEqual(c.backgroundItem.color, t.backgroundPressed), 1000, "pressed")
        mouseRelease(c)
        mouseMove(tc, tc.width - 1, tc.height - 1)
    }

    Component { id: dialogComp; LogosDialog { title: "Title"; message: "Message"; width: 300 } }
    Component { id: drawerComp; LogosDrawer { width: 200; height: 300 } }
    Component { id: toolTipComp; LogosToolTip { text: "Tip" } }

    function test_dialog() {
        const t = Theme.controls.dialog
        const dlg = make(dialogComp)
        dlg.open()
        tryVerify(() => dlg.opened)
        same(dlg.backgroundItem.color, t.background, "background")
        same(dlg.backgroundItem.border.color, t.border, "border")
        compare(dlg.backgroundItem.border.width, t.borderWidth)
        compare(dlg.backgroundItem.radius, t.radius)
        same(dlg.handleItem.color, t.handle, "handle")
        same(dlg.headerItem.color, t.text, "title")
        same(dlg.messageItem.color, t.textSecondary, "message")
        // The popup's item sits in the window's overlay, with the scrim.
        const overlay = dlg.backgroundItem.parent.parent
        const scrims = findAll(overlay, i => i.objectName === "modalScrim")
        verify(scrims.length > 0, "the scrim")
        same(scrims[0].color, t.scrim, "scrim")
        const lines = findAll(dlg.backgroundItem, i => i.color !== undefined && i.height === Theme.size.borderWidth
                                                       && i.visible !== undefined && i !== dlg.handleItem)
        verify(lines.length > 0, "the full page's line")
        same(lines[0].color, t.separator, "separator")
        dlg.close()
    }

    function test_drawer() {
        const t = Theme.controls.dialog
        const dr = make(drawerComp)
        same(dr.backgroundItem.color, t.background, "background")
        same(dr.backgroundItem.border.color, t.border, "border")
        compare(dr.backgroundItem.border.width, t.borderWidth)
    }

    function test_tool_tip() {
        const t = Theme.controls.toolTip
        const tip = make(toolTipComp)
        same(tip.backgroundItem.color, t.background, "bubble")
        compare(tip.backgroundItem.radius, t.radius)
        same(tip.tailItem.color, t.background, "tail")
        same(tip.labelItem.color, t.text, "text")
    }

    Component {
        id: pageBarComp
        LogosPageBar {
            width: 390; title: "Packages"; canGoBack: true; searchEnabled: true
            menu: LogosMenu { LogosMenuItem { text: "Reload" } }
        }
    }
    Component { id: pageHeaderComp; LogosPageHeader { width: 600; title: "Packages"; canGoBack: true } }
    Component {
        id: sectionsComp
        LogosSections {
            height: 480
            title: "Settings"
            sections: [{ title: "Dashboard" }, { title: "Apps" }]
            Rectangle {}
            Rectangle {}
        }
    }
    Component {
        id: wizardComp
        LogosWizard {
            width: 800; height: 500
            title: "Set up"
            steps: ["Setup", "Network", "Keys"]
            Rectangle {}
            Rectangle {}
            Rectangle {}
        }
    }

    function test_page_bar() {
        const t = Theme.controls.navigation.pageBar
        const b = make(pageBarComp)
        same(b.background.color, t.background, "background")
        compare(b.background.slot, "background", "a page's gradient would still paint it")
        same(b.dividerItem.color, t.divider, "divider")
        same(b.backIconItem.color, t.icon, "back arrow")
        same(b.titleItem.color, t.text, "title")
        same(b.searchItem.openButtonItem.iconColor, t.icon, "🔍")
        same(b.moreButtonItem.iconColor, t.icon, "⋯")
        mouseClick(b.searchItem.openButtonItem)
        same(b.dividerItem.color, t.dividerActive, "searching")
        // Open, the search is the bar, in the bar's colours.
        const flat = Theme.controls.search.flat
        verify(!Qt.colorEqual(t.text, flat.text) && !Qt.colorEqual(t.placeholder, flat.placeholder)
               && !Qt.colorEqual(t.searchIcon, flat.icon), "the fixture tells them apart")
        const s = b.searchItem.searchBarItem
        same(b.searchItem.closeButtonItem.iconColor, t.icon, "✕")
        same(s.textInput.color, t.text, "query")
        same(s.fieldItem.placeholderTextColor, t.placeholder, "placeholder")
        same(s.iconItem.children[1].colorizationColor, t.searchIcon, "magnifier")
        mouseClick(b.searchItem.closeButtonItem)
        // Wider, it is a search box with its own.
        b.width = 900
        tryVerify(() => !b.searchItem.folds)
        same(s.textInput.color, Theme.controls.search.text, "a box's query")
        same(s.fieldItem.placeholderTextColor, Theme.controls.search.placeholder, "a box's placeholder")
        same(s.iconItem.children[1].colorizationColor, Theme.controls.search.icon, "a box's magnifier")
    }

    function test_page_header() {
        const t = Theme.controls.navigation
        const h = make(pageHeaderComp)
        const back = h.backButtonItem.background
        compare(back.radius, t.radius)
        mousePress(h.backButtonItem)
        same(back.color, t.backgroundPressed, "pressed")
        mouseRelease(h.backButtonItem)
    }

    function test_sections() {
        const t = Theme.controls.navigation
        const desktop = make(sectionsComp, { width: 900 })
        tryVerify(() => desktop.listItem.itemAtIndex(1) !== null)
        const current = desktop.listItem.itemAtIndex(0), other = desktop.listItem.itemAtIndex(1)
        compare(current.radius, t.radius)
        same(current.highlightColor, t.sections.backgroundSelected, "selected")
        same(current.textColor, t.sections.textSelected, "selected text")
        same(other.textColor, t.sections.text, "text")
        // On the page at rest and hovered, whatever a list item's background is.
        same(other.backgroundItem.color, "transparent", "at rest")
        other.hoverEnabled = true
        mouseMove(other, other.width / 2, other.height / 2)
        tryVerify(() => other.hovered)
        same(other.labelItem.color, t.sections.textHover, "hovered")
        same(other.backgroundItem.color, "transparent", "hovered")
        mouseMove(tc, tc.width - 1, tc.height - 1)
        same(desktop.sectionItem.color, t.sections.card, "section card")
        compare(desktop.sectionItem.radius, t.sections.cardRadius)
        const phone = make(sectionsComp, { width: 390 })
        const listCard = phone.phoneListItem.contentChildren[0]
        same(listCard.color, t.sections.card, "phone list card")
        compare(listCard.radius, t.sections.cardRadius)
        phone.currentIndex = 1
        tryVerify(() => phone.backRowItem.visible)
        const back = phone.backRowItem.background
        compare(back.radius, t.radius)
        mousePress(phone.backRowItem)
        same(back.color, t.backgroundPressed, "back pressed")
        mouseRelease(phone.backRowItem)
    }

    function test_wizard_steps() {
        const t = Theme.controls.navigation.wizard
        const w = make(wizardComp)
        w.currentIndex = 1
        const steps = []
        for (let i = 0; i < 3; ++i)
            steps.push(findAll(w.railItem, c => c.objectName === "railStep" + i)[0])
        same(steps[0].children[0].color, t.stepDone, "done")
        same(steps[1].children[0].color, t.stepDone, "current")
        same(steps[2].children[0].color, t.step, "ahead")
        same(steps[1].children[1].color, t.textCurrent, "current label")
        same(steps[2].children[1].color, t.text, "label")
    }
}
