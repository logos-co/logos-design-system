import QtQuick
import QtTest

import Logos.Theme
import Logos.Controls
import LogosTests

TestCase {
    id: root
    name: "LogosButton"
    width: 400
    height: 200
    // Input can't reach anything in an invisible TestCase, the default.
    visible: true
    when: windowShown

    LogosButton {
        id: btn
        text: "Click me"
        anchors.centerIn: parent
    }

    // Sizing pair: same label, one with an icon. Declared rather than toggled
    // at runtime because the layout only re-reads an item's visibility when
    // the scene itself is shown, which it is not under the test runner.
    LogosButton {
        id: plainSizing
        text: "A label long enough to clear the minimum width"
    }

    LogosButton {
        id: iconSizing
        text: plainSizing.text
        leadingIcon.source: "qrc:/test-icon.png"
    }

    LogosButton {
        id: bothIconsSizing
        text: plainSizing.text
        leadingIcon.source: "qrc:/test-icon.png"
        trailingIcon.source: "qrc:/test-icon.png"
    }

    // Not reset by init(), whose icon colours would replace the defaults.
    LogosButton {
        id: primaryDefaults
        text: "Go"
        variant: LogosButton.Variant.Primary
        leadingIcon.source: "qrc:/test-icon.png"
        trailingIcon.source: "qrc:/test-icon.png"
    }

    LogosButton {
        id: secondaryDefaults
        text: "Go"
        leadingIcon.source: "qrc:/test-icon.png"
    }

    SignalSpy {
        id: clickedSpy
        target: btn
        signalName: "clicked"
    }

    function init() {
        clickedSpy.clear()
        btn.enabled = true
        btn.width = undefined
        btn.height = undefined
        btn.text = "Click me"
        btn.variant = LogosButton.Variant.Secondary
        btn.compact = false
        btn.leadingIcon.source = ""
        btn.leadingIcon.color = Theme.palette.text
        btn.trailingIcon.source = ""
        btn.trailingIcon.color = Theme.palette.text
        btn.font.pixelSize = Theme.typography.secondaryText
        btn.focus = false
    }

    // A test that switches theme or density and fails must not leave it switched.
    function cleanup() {
        ThemeManager.setDensity("")
        mouseMove(root, root.width - 1, root.height - 1)
        ThemeManager.select("dark")
    }

    function test_renders_text() {
        compare(btn.text, "Click me")
    }

    function test_text_setter_updates_label() {
        btn.text = "Updated"
        compare(btn.text, "Updated")
    }

    function test_emits_clicked_when_enabled() {
        btn.mouseAreaItem.clicked(null)
        compare(clickedSpy.count, 1)
    }

    function test_disabled_propagates_to_mousearea() {
        btn.enabled = false
        compare(btn.mouseAreaItem.enabled, false)
        btn.enabled = true
        compare(btn.mouseAreaItem.enabled, true)
    }

    function test_neutral_by_default() {
        compare(btn.variant, LogosButton.Variant.Secondary)
        tryCompare(btn.backgroundItem, "color", Theme.palette.backgroundSecondary)
    }

    function test_primary_uses_primary_background() {
        btn.variant = LogosButton.Variant.Primary
        tryCompare(btn.backgroundItem, "color", Theme.palette.primary)
    }

    function test_primary_pressed_uses_primary_pressed_fill() {
        const primary = LogosButton.Variant.Primary
        // (enabled, variant, pressed, hovered, focused)
        compare(btn._backgroundColor(true, primary, false, false, false), Theme.palette.primary)
        compare(btn._backgroundColor(true, primary, false, true, false), Theme.palette.primaryHover)
        compare(btn._backgroundColor(true, primary, false, false, true), Theme.palette.primaryHover)
        compare(btn._backgroundColor(true, primary, true, true, true), Theme.palette.primaryPressed)
        compare(btn._backgroundColor(true, primary, true, false, false), Theme.palette.primaryPressed)

        btn.variant = LogosButton.Variant.Primary
        tryCompare(btn.backgroundItem, "color", Theme.palette.primary)
    }

    // logos-basecamp#546: the label was Theme.palette.text on primary. Under
    // test.light the two differ (black on its light primary, #171717 text).
    function test_primary_content_uses_primary_foreground() {
        verify(ThemeManager.select("test.light"))
        verify(!Qt.colorEqual(Theme.palette.primaryForeground, Theme.palette.text))
        compare(primaryDefaults.labelItem.color, Theme.palette.primaryForeground)
        compare(primaryDefaults.leadingIconItem.color, Theme.palette.primaryForeground)
        compare(primaryDefaults.trailingIconItem.color, Theme.palette.primaryForeground)
        compare(secondaryDefaults.labelItem.color, Theme.palette.text)
        compare(secondaryDefaults.leadingIconItem.color, Theme.palette.text)
    }

    function test_secondary_pressed_uses_background_fill() {
        const secondary = LogosButton.Variant.Secondary
        compare(btn._backgroundColor(true, secondary, false, false, false), Theme.palette.backgroundSecondary)
        compare(btn._backgroundColor(true, secondary, false, true, false), Theme.palette.backgroundMuted)
        compare(btn._backgroundColor(true, secondary, false, false, true), Theme.palette.backgroundMuted)
        compare(btn._backgroundColor(true, secondary, true, true, true), Theme.palette.background)
        compare(btn._backgroundColor(true, secondary, true, false, false), Theme.palette.background)

        tryCompare(btn.backgroundItem, "color", Theme.palette.backgroundSecondary)
    }

    function test_disabled_wins_over_primary() {
        btn.variant = LogosButton.Variant.Primary
        btn.leadingIcon.source = "qrc:/test-icon.png"
        btn.enabled = false
        tryCompare(btn.backgroundItem, "color", Theme.palette.backgroundMuted)
        compare(btn.labelItem.color, Theme.palette.textMuted)
        compare(btn.leadingIconItem.color, Theme.palette.textMuted)
    }

    function test_icon_source_is_empty_after_init() {
        compare(btn.leadingIcon.source.toString(), "")
        compare(btn.trailingIcon.source.toString(), "")
    }

    function test_icon_source_round_trips() {
        btn.leadingIcon.source = "qrc:/test-icon.png"
        compare(btn.leadingIcon.source.toString(), "qrc:/test-icon.png")
        btn.leadingIcon.source = ""
        compare(btn.leadingIcon.source.toString(), "")
    }

    function test_leading_and_trailing_icons_are_independent() {
        btn.leadingIcon.source = "qrc:/test-icon.png"
        compare(btn.leadingIconItem.source.toString(), "qrc:/test-icon.png")
        compare(btn.trailingIconItem.source.toString(), "")
        btn.trailingIcon.source = "qrc:/other-icon.png"
        compare(btn.leadingIconItem.source.toString(), "qrc:/test-icon.png")
        compare(btn.trailingIconItem.source.toString(), "qrc:/other-icon.png")
    }

    function test_icon_tint_follows_icon_color() {
        btn.leadingIcon.source = "qrc:/test-icon.png"
        btn.leadingIcon.color = Theme.palette.primary
        compare(btn.leadingIconItem.color, Theme.palette.primary)
    }

    function test_label_font_follows_the_button_font() {
        compare(btn.labelItem.font.pixelSize, Theme.typography.secondaryText)
        btn.font.pixelSize = Theme.typography.primaryText
        compare(btn.labelItem.font.pixelSize, Theme.typography.primaryText)
    }

    function test_long_text_is_elided() {
        btn.width = 120
        btn.text = "This is a very long label that will not fit inside the button width"
        // The label is only laid out on the next polish, so poll rather than
        // read the width straight after the assignment.
        tryVerify(function() { return btn.labelItem.width <= btn.width })
        compare(btn.labelItem.truncated, true)
    }

    function test_default_width_fits_the_label() {
        btn.text = "This is a very long label that will not fit inside 100px"
        tryCompare(btn.labelItem, "truncated", false)
        verify(btn.width >= btn.labelItem.implicitWidth + btn.leftPadding + btn.rightPadding)
    }

    function test_short_label_keeps_the_minimum_width() {
        btn.text = "OK"
        tryCompare(btn, "implicitWidth", 100)
    }

    function test_icon_adds_a_single_slot_to_the_width() {
        tryCompare(iconSizing.labelItem, "truncated", false)
        compare(iconSizing.implicitWidth,
                plainSizing.implicitWidth + iconSizing.leadingIcon.size + iconSizing.contentItem.spacing)
    }

    function test_both_icons_add_two_slots_to_the_width() {
        tryCompare(bothIconsSizing.labelItem, "truncated", false)
        compare(bothIconsSizing.implicitWidth,
                iconSizing.implicitWidth + bothIconsSizing.trailingIcon.size + bothIconsSizing.contentItem.spacing)
    }

    function test_height_clears_the_label() {
        verify(btn.implicitHeight >= btn.labelItem.implicitHeight + btn.topPadding + btn.bottomPadding)
    }

    function test_height_is_the_same_with_and_without_an_icon() {
        compare(iconSizing.implicitHeight, plainSizing.implicitHeight)
    }

    function test_compact_lowers_both_floors() {
        btn.text = "OK"
        btn.compact = true
        tryCompare(btn, "implicitWidth", 72)
        tryCompare(btn, "implicitHeight", 32)
    }

    function test_compact_still_clears_its_label() {
        btn.compact = true
        btn.text = "A label long enough to clear the compact minimum width"
        tryCompare(btn.labelItem, "truncated", false)
        verify(btn.implicitWidth > 72)
        verify(btn.implicitHeight >= btn.labelItem.implicitHeight + btn.topPadding + btn.bottomPadding)
    }

    function test_compact_does_not_change_the_palette() {
        const regular = btn._backgroundColor
        btn.compact = true
        compare(btn._backgroundColor, regular)
    }

    function test_explicit_size_wins() {
        btn.width = 300
        btn.height = 60
        tryCompare(btn, "width", 300)
        tryCompare(btn, "height", 60)
    }

    function test_joins_tab_focus_chain() {
        compare(btn.activeFocusOnTab, true)
        compare(btn.focusPolicy, Qt.StrongFocus)
    }

    function test_space_emits_clicked_when_focused() {
        btn.forceActiveFocus()
        tryCompare(btn, "activeFocus", true)
        keyClick(Qt.Key_Space)
        compare(clickedSpy.count, 1)
    }

    function test_space_shows_pressed_while_held() {
        btn.forceActiveFocus()
        tryCompare(btn, "activeFocus", true)
        keyPress(Qt.Key_Space)
        tryCompare(btn, "pressed", true)
        tryCompare(btn.backgroundItem, "color", Theme.palette.background)
        keyRelease(Qt.Key_Space)
        tryCompare(btn, "pressed", false)
        compare(clickedSpy.count, 1)
    }

    function test_enter_emits_clicked_when_focused() {
        btn.forceActiveFocus()
        tryCompare(btn, "activeFocus", true)
        keyClick(Qt.Key_Return)
        compare(clickedSpy.count, 1)
    }

    function test_disabled_ignores_keyboard_activate() {
        btn.enabled = false
        btn.forceActiveFocus()
        keyClick(Qt.Key_Space)
        compare(clickedSpy.count, 0)
    }

    function test_focus_uses_hover_fill() {
        btn.forceActiveFocus()
        tryCompare(btn, "activeFocus", true)
        tryCompare(btn.backgroundItem, "color", Theme.palette.backgroundMuted)
        tryCompare(btn.backgroundItem.border, "color", Theme.palette.overlayOrange)
    }

    // ---- Density and touch ----

    Component { id: longPressSpy; SignalSpy {} }

    // Input reaches a new item once it has been rendered.
    function createRendered(component, properties) {
        const item = createTemporaryObject(component, root, properties || {})
        waitForRendering(item)
        return item
    }

    function holdOn(item) {
        mousePress(item)
        wait(Qt.styleHints.mousePressAndHoldInterval + 300)
        mouseRelease(item)
    }

    function spyFor(target, signalName) {
        return createTemporaryObject(longPressSpy, root, { target: target, signalName: signalName })
    }

    function test_density_scales_the_padding_data() {
        return [
            { tag: "compact",     density: "compact",     x: 14, y: 10, compactX: 10, compactY: 7 },
            { tag: "comfortable", density: "comfortable", x: 16, y: 12, compactX: 12, compactY: 8 },
            { tag: "touch",       density: "touch",       x: 19, y: 14, compactX: 14, compactY: 10 },
        ]
    }

    function test_density_scales_the_padding(data) {
        ThemeManager.setDensity(data.density)
        compare(btn.leftPadding, data.x)
        compare(btn.rightPadding, data.x)
        compare(btn.topPadding, data.y)
        compare(btn.bottomPadding, data.y)
        btn.compact = true
        compare(btn.leftPadding, data.compactX)
        compare(btn.rightPadding, data.compactX)
        compare(btn.topPadding, data.compactY)
        compare(btn.bottomPadding, data.compactY)
    }

    function test_density_scales_the_height_data() {
        return [
            { tag: "compact",     density: "compact",     height: 37 },
            { tag: "comfortable", density: "comfortable", height: 44 },
            { tag: "touch",       density: "touch",       height: 53 },
        ]
    }

    function test_density_scales_the_height(data) {
        ThemeManager.setDensity(data.density)
        btn.text = "OK"
        compare(btn.implicitHeight, data.height)
    }

    // Its label and padding need a little more than compact's 27.
    function test_compact_density_makes_a_compact_button_smaller() {
        btn.text = "OK"
        btn.compact = true
        ThemeManager.setDensity("compact")
        verify(btn.implicitHeight < 32)
    }

    function test_touch_keeps_a_compact_button_at_the_touch_target() {
        btn.text = "OK"
        btn.compact = true
        ThemeManager.setDensity("touch")
        compare(btn.implicitHeight, Theme.size.touchTarget)
    }

    Component {
        id: withTooltip
        LogosButton {
            text: "OK"
            readonly property alias tip: tooltip
            LogosToolTip { id: tooltip; text: "Tip" }
        }
    }
    Component {
        id: withoutTooltip
        LogosButton { text: "OK" }
    }

    // At touch density a long-press shows the tooltip instead of doing the
    // action; a tap still does it.
    function test_touch_long_press_opens_the_tooltip_instead_of_clicking() {
        ThemeManager.setDensity("touch")
        const c = createRendered(withTooltip)
        const spy = spyFor(c, "clicked")
        holdOn(c)
        tryCompare(c.tip, "opened", true)
        compare(spy.count, 0)
        mouseClick(c)
        compare(spy.count, 1)
    }

    // Without a tooltip a long-press is a click, so a slow press still works.
    function test_touch_long_press_without_a_tooltip_clicks() {
        ThemeManager.setDensity("touch")
        const c = createRendered(withoutTooltip)
        const spy = spyFor(c, "clicked")
        holdOn(c)
        compare(spy.count, 1)
    }

    function test_desktop_long_press_clicks() {
        const c = createRendered(withTooltip)
        const spy = spyFor(c, "clicked")
        holdOn(c)
        compare(spy.count, 1)
        verify(!c.tip.opened)
    }

    Component {
        id: pinnedButton
        LogosButton { text: "Reload"; implicitWidth: 100; implicitHeight: 36 }
    }

    // A button set shorter than its padding allows (the storybook's 36 px
    // header buttons at comfortable and touch density) keeps its label centred.
    function test_a_short_button_keeps_its_label_centred_data() {
        return [ { tag: "compact" }, { tag: "comfortable" }, { tag: "touch" } ]
    }
    function test_a_short_button_keeps_its_label_centred(data) {
        ThemeManager.setDensity(data.tag)
        const btn = createTemporaryObject(pinnedButton, root)
        waitForRendering(btn)
        compare(btn.height, 36)
        const label = btn.labelItem
        const centre = label.mapToItem(btn, 0, 0).y + label.height / 2
        verify(Math.abs(centre - btn.height / 2) <= 1, "label centre " + centre + " in a " + btn.height + " px button")
        ThemeManager.setDensity("")
    }

    // ----- a theme's component styles -----

    // test.styled (tests/fixtures/themes) styles buttons: pill corners, a 2px
    // outline, its own backgrounds and focus outline.
    function test_a_theme_styles_the_button() {
        verify(ThemeManager.select("test.styled"))
        const s = Theme.controls.button.secondary
        compare(btn.backgroundItem.radius, 999)
        compare(btn.backgroundItem.border.width, 2)
        compare(btn._backgroundColor(true, LogosButton.Variant.Secondary, false, false, false), s.background)
        compare(btn.backgroundItem.color, Qt.color("#2A2148"))
        compare(btn.backgroundItem.border.color, Qt.color("#123456"))
        compare(btn.labelItem.color, s.text)
        mouseMove(btn, btn.width / 2, btn.height / 2)
        tryCompare(btn.backgroundItem, "color", s.backgroundHover)
        compare(btn.backgroundItem.border.color, Qt.color("#FF5E8A"))
        mousePress(btn, btn.width / 2, btn.height / 2)
        tryCompare(btn.backgroundItem, "color", s.backgroundPressed)
        mouseRelease(btn, btn.width / 2, btn.height / 2)

        const p = createTemporaryObject(primaryButton, root)
        compare(p.backgroundItem.color, Qt.color("#4B32C8"))
        compare(p.labelItem.color, Qt.color("#FFFFFF"))
        compare(p.backgroundItem.border.color, Qt.color("#4B32C8"))
        // Disabled stays the palette's.
        p.enabled = false
        compare(p.backgroundItem.color, Theme.palette.backgroundMuted)
        compare(p.labelItem.color, Theme.palette.textMuted)
    }

    // A theme without outlines still leaves the ring that shows focus.
    function test_the_active_ring_stays_without_an_outline() {
        verify(ThemeManager.select("test.outlineless"))
        compare(btn.backgroundItem.border.width, 0)
        btn.forceActiveFocus()
        compare(btn.backgroundItem.border.width, Theme.size.borderWidth)
        compare(btn.backgroundItem.border.color, Theme.controls.button.borderActive)
        btn.focus = false
    }

    // A button given its own corners keeps them under a theme's.
    function test_its_own_radius_wins_over_the_theme() {
        verify(ThemeManager.select("test.styled"))
        const p = createTemporaryObject(primaryButton, root, { radius: 4 })
        compare(p.backgroundItem.radius, 4)
        compare(btn.backgroundItem.radius, 999)
    }

    // ----- a theme's gradients -----

    Component {
        id: primaryButton
        LogosButton { text: "Go"; variant: LogosButton.Variant.Primary }
    }

    // Only an enabled Primary button takes the "primary" gradient.
    function test_primary_takes_the_themes_gradient() {
        verify(ThemeManager.select("test.gradient"))
        const p = createTemporaryObject(primaryButton, root)
        verify(p.backgroundItem.hasGradient)
        compare(p.backgroundItem.border.width, 0)
        verify(!btn.backgroundItem.hasGradient)
        p.enabled = false
        verify(!p.backgroundItem.hasGradient)
        compare(p.backgroundItem.color, Theme.palette.backgroundMuted)
        p.enabled = true
        verify(ThemeManager.select("dark"))
        verify(!p.backgroundItem.hasGradient)
        compare(p.backgroundItem.border.width, Theme.size.borderWidth)
    }

    // Under a translucent gradient is the palette's primary, not the hover
    // colour: the tint alone says it is hovered.
    function test_hover_keeps_the_primary_under_a_translucent_gradient() {
        verify(ThemeManager.select("test.translucent"))
        const p = createTemporaryObject(primaryButton, root, { x: 10, y: 10 })
        waitForRendering(p)
        const at = Qt.point(p.x + 10, p.y + p.height / 2)
        const rest = grabImage(root).pixel(at.x, at.y)
        mouseMove(p, p.width / 2, p.height / 2)
        tryVerify(() => p.hovered)
        const hovered = grabImage(root).pixel(at.x, at.y)
        const tint = Theme.palette.primaryForeground
        const expected = Qt.rgba(rest.r * 0.92 + tint.r * 0.08, rest.g * 0.92 + tint.g * 0.08,
                                 rest.b * 0.92 + tint.b * 0.08, 1)
        verify(Math.abs(hovered.r - expected.r) <= 3 / 255 && Math.abs(hovered.g - expected.g) <= 3 / 255
               && Math.abs(hovered.b - expected.b) <= 3 / 255, hovered + " is not " + expected)
    }

    // A label the theme sets is the label over the gradient too, and hover
    // tints with it.
    function test_a_themes_label_over_the_gradient() {
        verify(ThemeManager.select("test.gradient-label"))
        const p = createTemporaryObject(primaryButton, root, { x: 10, y: 10 })
        waitForRendering(p)
        verify(p.backgroundItem.hasGradient)
        const label = Qt.color("#3A0A1A")
        compare(p.labelItem.color, label)
        mouseMove(p, p.width / 2, p.height / 2)
        tryVerify(() => Math.abs(p.backgroundItem.stateLayer.a - 0.08) < 0.01)
        compare(p.backgroundItem.stateLayer, Qt.rgba(label.r, label.g, label.b, 0.08))
    }

    // Over the gradient, hover and press tint it; the focus ring stays.
    function test_hover_and_press_tint_the_gradient() {
        verify(ThemeManager.select("test.gradient"))
        const p = createTemporaryObject(primaryButton, root, { x: 10, y: 10 })
        waitForRendering(p)
        compare(p.backgroundItem.stateLayer.a, 0)
        mouseMove(p, p.width / 2, p.height / 2)
        tryVerify(() => Math.abs(p.backgroundItem.stateLayer.a - 0.08) < 0.01)
        compare(p.backgroundItem.border.width, Theme.size.borderWidth)
        compare(p.backgroundItem.border.color, Theme.palette.overlayOrange)
        mousePress(p, p.width / 2, p.height / 2)
        tryVerify(() => Math.abs(p.backgroundItem.stateLayer.a - 0.2) < 0.01)
        compare(p.backgroundItem.stateLayer, Qt.rgba(0, 0, 0, 0.2))
        mouseRelease(p, p.width / 2, p.height / 2)
    }
}
