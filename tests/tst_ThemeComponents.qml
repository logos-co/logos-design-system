import QtQuick
import QtTest

import Logos.Theme
import LogosTests

// A theme's `components`: the styles it gives kinds of control
// (docs/themes.md). test.styled is in tests/fixtures/themes.
TestCase {
    id: tc
    name: "ThemeComponents"

    function cleanup() {
        ThemeManager.select("dark")
    }

    function doc(components, palette, gradients) {
        var d = { formatVersion: 1, id: "test.doc", name: "Doc", author: "tests", mode: "dark",
                  components: components }
        if (palette)
            d.palette = palette
        if (gradients)
            d.gradients = gradients
        return JSON.stringify(d)
    }
    function hasWarning(r, text) {
        return r.warnings.join("\n").indexOf(text) >= 0
    }
    function same(actual, expected, what) {
        verify(Qt.colorEqual(actual, expected), (what || "") + ": " + actual + " is not " + expected)
    }
    // Within a rounding step, for colours ThemeStore works out.
    function near(actual, expected, what) {
        const a = Qt.color(actual), e = Qt.color(expected), t = 1.5 / 255
        verify(Math.abs(a.r - e.r) <= t && Math.abs(a.g - e.g) <= t && Math.abs(a.b - e.b) <= t
               && Math.abs(a.a - e.a) <= t, (what || "") + ": " + a + " is not " + e)
    }
    function token(kind, variant, key) {
        return valueIn(Theme.controls, kind, variant, key)
    }
    // A kind's key in ControlTokens: `switch`'s are in `toggle`, a name
    // JavaScript reserves.
    function valueIn(tokens, kind, variant, key) {
        const group = tokens[kind === "switch" ? "toggle" : kind]
        return variant ? group[variant][key] : group[key]
    }

    Component {
        id: tokensComp
        ControlTokens {
            size: Theme.size
            spacing: Theme.spacing
            density: "comfortable"
            touch: false
            components: ({})
        }
    }

    // ThemeStore's table and ControlTokens.qml give every key the same
    // default. Each palette colour is a different one here, so a default
    // naming the wrong one shows, though Dark has some equal.
    function test_defaults_are_the_controls_own() {
        const palette = {}
        const names = ThemeTestHelper.paletteTokens()
        for (let i = 0; i < names.length; ++i)
            palette[names[i]] = Qt.rgba(i / 255, 1 - i / 255, 0.5, 1)
        const tokens = createTemporaryObject(tokensComp, tc, { palette: palette })
        verify(tokens)
        const defaults = ThemeTestHelper.componentDefaults()
        verify(defaults.length > 0)
        const at = d => d.kind + "." + (d.variant ? d.variant + "." : "") + d.key
        const read = (kind, variant, key) => valueIn(tokens, kind, variant, key)
        for (const d of defaults) {
            const actual = read(d.kind, d.variant, d.key)
            verify(actual !== undefined, at(d) + " is missing from ControlTokens")
            verify(token(d.kind, d.variant, d.key) !== undefined, at(d) + " is missing from Theme.controls")
            if (d.type === "length")
                compare(actual, isNaN(Number(d.default)) ? ThemeTestHelper.metric(d.default) : Number(d.default),
                        at(d))
            else if (d.default[0] === "@")
                same(actual, read(d.kind, d.variant, d.default.slice(1)), at(d))
            else if (d.default.indexOf(":") > 0) {
                const c = palette[d.default.split(":")[0]]
                same(actual, Qt.rgba(c.r, c.g, c.b, Number(d.default.split(":")[1])), at(d))
            } else if (d.default[0] === "#")
                same(actual, d.default.length === 9 ? "#" + d.default.slice(7) + d.default.slice(1, 7) : d.default,
                     at(d))
            else
                same(actual, palette[d.default], at(d))
        }
    }

    // Every key a theme may set is typed once per kind, with a default and
    // labels that name its own colours.
    function test_the_table_is_consistent() {
        compare(ThemeTestHelper.componentTableProblems(), [])
    }

    // Each key reaches its own token, and each token a theme can style is in
    // the table: a misspelt d.style() would fall back to its default unseen.
    function test_every_key_reaches_its_token() {
        const defaults = ThemeTestHelper.componentDefaults()
        const components = {}
        const expected = []
        for (let i = 0; i < defaults.length; ++i) {
            const d = defaults[i]
            const kind = components[d.kind] = components[d.kind] || {}
            const group = d.variant ? (kind[d.variant] = kind[d.variant] || {}) : kind
            // Unlike any default or other key; the store would clamp a length, not these.
            group[d.key] = d.type === "length" ? 1000 + i
                                               : Qt.rgba((i % 251) / 255, ((i * 7) % 253) / 255, 0.25, 1)
            expected.push({ d: d, value: group[d.key] })
        }
        const tokens = createTemporaryObject(tokensComp, tc, { palette: Theme.palette, components: components })
        verify(tokens)
        for (const e of expected) {
            const d = e.d, at = d.kind + "." + (d.variant ? d.variant + "." : "") + d.key
            const actual = valueIn(tokens, d.kind, d.variant, d.key)
            if (d.type === "length")
                compare(actual, e.value, at)
            else
                same(actual, e.value, at)
        }
        const rows = defaults.map(d => d.kind + "." + d.variant + "." + d.key)
        const calls = ThemeTestHelper.styleCalls()
        verify(calls.length > 0, "ControlTokens.qml couldn't be read")
        for (const c of calls)
            verify(rows.indexOf(c) >= 0, c + " is styled in ControlTokens.qml but not in ThemeStore's table")
        for (const r of rows)
            compare(calls.filter(c => c === r).length, 1, r + " is read once in ControlTokens.qml")
    }

    // test.styled: corners and outline, a background for every button, its
    // own for Primary, and a palette colour to follow.
    function test_a_theme_styles_its_buttons() {
        verify(ThemeManager.select("test.styled"))
        const b = Theme.controls.button
        compare(b.radius, 999)
        compare(b.borderWidth, 2)
        same(b.borderActive, "#FF5E8A", "borderActive")
        // The variant's own background wins over the kind's.
        same(b.primary.background, "#4B32C8", "primary")
        same(b.primary.text, "#FFFFFF", "primary text")
        same(b.primary.border, "#4B32C8", "primary border follows its background")
        same(b.secondary.background, "#2A2148", "secondary, from the kind")
        same(b.secondary.border, "#123456", "the theme's surfaceRaised")
        ThemeManager.select("dark")
        compare(b.radius, Theme.spacing.radiusXlarge)
        same(b.secondary.background, Theme.palette.backgroundSecondary, "back to Dark")
    }

    // A background brings its hover (the label's colour at 8%), its press
    // (black at 20%) and a label that reads on it.
    function test_states_and_label_follow_a_background() {
        verify(ThemeManager.select("test.styled"))
        const b = Theme.controls.button
        near(b.primary.backgroundHover, "#5942CC", "primary hover")
        near(b.primary.backgroundPressed, "#3C28A0", "primary pressed")
        same(b.secondary.text, "#FFFFFF", "a label picked for #2A2148")
        near(b.secondary.backgroundHover, "#3B3357", "secondary hover")
        near(b.secondary.backgroundPressed, "#221A3A", "secondary pressed")
        // A light background gets a black label, and a hover towards it.
        const light = ThemeTestHelper.componentsOf(doc({ button: { background: "#F0F0F0" } }))
        same(light.button.secondary.text, "#000000", "label on light")
        near(light.button.secondary.backgroundHover, "#DDDDDD", "darker hover")
        // What the theme sets itself stays.
        const own = ThemeTestHelper.componentsOf(doc({ button: { secondary: {
            background: "#F0F0F0", backgroundHover: "#00FF00", text: "#202020" } } }))
        same(own.button.secondary.backgroundHover, "#00FF00")
        same(own.button.secondary.text, "#202020")
        // A label on the kind stays the label of a variant's background.
        const kindText = ThemeTestHelper.componentsOf(doc({ button: { text: "#FFFF00",
                                                                      primary: { background: "#000000" } } }))
        same(kindText.button.primary.text, "#FFFF00", "the kind's label")
        near(kindText.button.primary.backgroundHover, "#141400", "hover in the kind's label colour")
    }

    // A translucent background shows over the page: its label is picked, and
    // checked, on what shows.
    function test_a_translucent_background_is_read_over_the_page() {
        const onDark = ThemeTestHelper.componentsOf(doc({ button: { secondary: { background: "#FFFFFF1A" } } }))
        same(onDark.button.secondary.text, "#FFFFFF", "white over Dark's page, not black for white")
        const ghost = ThemeTestHelper.componentsOf(doc({ button: { secondary: { background: "#00000000" } } },
                                                       { background: "#FAFAFA" }))
        same(ghost.button.secondary.text, "#000000", "black over a light page")
        const reads = ThemeTestHelper.parse(doc({ button: { secondary: { background: "#FFFFFF1A",
                                                                         text: "#FFFFFF" } } }))
        verify(!hasWarning(reads, "hard to read"), reads.warnings.join("; "))
        const lost = ThemeTestHelper.parse(doc({ button: { secondary: { background: "#FFFFFF1A",
                                                                        text: "#333333" } } }))
        verify(hasWarning(lost, "'components.button.secondary.text' is hard to read on its background ("),
               lost.warnings.join("; "))
    }

    // Only what the theme changes: a group without a colour of its own keeps
    // the control's defaults, and follows the palette.
    function test_only_what_the_theme_changes() {
        const r = ThemeTestHelper.componentsOf(doc({ button: { radius: 4 } }))
        compare(r.button.radius, 4)
        verify(r.button.primary === undefined)
        verify(r.button.secondary === undefined)
        compare(Object.keys(ThemeTestHelper.componentsOf(doc({}))).length, 0)
        const p = ThemeTestHelper.componentsOf(doc({ button: { secondary: { border: "primary" } } },
                                                   { primary: "#00AA00" }))
        same(p.button.secondary.border, "#00AA00", "a palette name, the theme's own colour")
        verify(p.button.primary === undefined)
        same(p.button.secondary.background, ThemeRegistry.paletteOf("dark").backgroundSecondary,
             "the rest of the group as by default")
    }

    function test_shapes_are_clamped() {
        const r = ThemeTestHelper.parse(doc({ button: { radius: 5000, borderWidth: -1 } }))
        verify(r.ok)
        verify(hasWarning(r, "'components.button.radius' 5000 is outside 0 to 999; clamped"), r.warnings.join("; "))
        verify(hasWarning(r, "'components.button.borderWidth' -1 is outside 0 to 4; clamped"), r.warnings.join("; "))
        const c = ThemeTestHelper.componentsOf(doc({ button: { radius: 5000, borderWidth: -1 } }))
        compare(c.button.radius, 999)
        compare(c.button.borderWidth, 0)
    }

    // Unknown controls and keys warn, so a newer theme still installs; a bad
    // value fails an install, and is dropped when an installed file loads.
    function test_unknown_and_bad_values() {
        const lenient = ThemeTestHelper.parse(doc({
            widget: { radius: 2 },
            button: { shadow: 3, primary: { glow: "#FFFFFF", background: "nope" },
                      secondary: "#FFFFFF", text: 12 }
        }))
        verify(lenient.ok, lenient.errors.join("; "))
        const w = lenient.warnings.join("; ")
        verify(hasWarning(lenient, "unknown control 'components.widget' ignored"), w)
        verify(hasWarning(lenient, "unknown key 'components.button.shadow' ignored"), w)
        verify(hasWarning(lenient, "unknown key 'components.button.primary.glow' ignored"), w)
        verify(hasWarning(lenient, "'components.button.primary.background' is not #RRGGBB, #RRGGBBAA or a palette colour; ignored"), w)
        verify(hasWarning(lenient, "'components.button.secondary' is not an object; ignored"), w)
        verify(hasWarning(lenient, "'components.button.text' is not #RRGGBB, #RRGGBBAA or a palette colour; ignored"), w)
        verify(lenient.theme.components.button === undefined, "nothing usable was left")

        const strict = ThemeTestHelper.parse(doc({ button: { primary: { background: "nope" } } }), true)
        verify(!strict.ok)
        compare(strict.errors[0], "'components.button.primary.background' is not #RRGGBB, #RRGGBBAA or a palette colour")
        const notObject = ThemeTestHelper.parse(JSON.stringify({ formatVersion: 1, id: "test.doc", name: "Doc",
                                                                 author: "tests", mode: "dark", components: 3 }), true)
        compare(notObject.errors[0], "'components' is not an object")
        verify(!hasWarning(ThemeTestHelper.parse(doc({ button: { radius: 8 } })), "unknown key 'components'"))
    }

    // Labels under 4.5:1, WCAG's minimum for text this size, warn: here
    // black on #808080 reads (5.3:1), hovered too (4.6:1), not pressed (3.6:1).
    function test_hard_to_read_labels_warn() {
        const r = ThemeTestHelper.parse(doc({ button: { secondary: { background: "#808080", text: "#000000" } } }))
        verify(hasWarning(r, "'components.button.secondary.text' is hard to read on its background when pressed (3.6:1)"),
               r.warnings.join("; "))
        verify(!hasWarning(r, "when hovered") && !hasWarning(r, "background ("), r.warnings.join("; "))
        const flat = ThemeTestHelper.parse(doc({ button: { text: "#777777", background: "#808080" } }))
        verify(hasWarning(flat, "'components.button.primary.text' is hard to read on its background ("), flat.warnings.join("; "))
        verify(hasWarning(flat, "'components.button.secondary.text' is hard to read on its background ("), flat.warnings.join("; "))
        // A theme that styles nothing isn't held to it: Dark's own primary is under 4.5:1.
        verify(!hasWarning(ThemeTestHelper.parse(doc({ button: { radius: 8 } })), "hard to read"))
        // Nor one that styles an outline only.
        const outline = ThemeTestHelper.parse(doc({ button: { border: "#3A2F66" } }))
        verify(!hasWarning(outline, "hard to read"), outline.warnings.join("; "))
        // A hover of its own is checked, on its own: white on #808080 is 3.9:1.
        const hover = ThemeTestHelper.parse(doc({ button: { secondary: { backgroundHover: "#808080" } } }))
        verify(hasWarning(hover, "'components.button.secondary.text' is hard to read on its background when hovered (3.9:1)"),
               hover.warnings.join("; "))
        verify(!hasWarning(hover, "background (") && !hasWarning(hover, "primary"), hover.warnings.join("; "))
    }

    // Primary's gradient paints it: a background of its own doesn't show, so
    // nothing follows from it, and its label is checked on the gradient.
    function test_the_primary_gradient_paints_primary_buttons() {
        const gradients = { primary: { type: "linear", stops: [[0, "#FFB36B"], [1, "#FF5E8A"]] } }
        const r = ThemeTestHelper.parse(doc({ button: { primary: { background: "#202020" } } }, null, gradients))
        verify(hasWarning(r, "'components.button.primary.background' doesn't show: 'gradients.primary' paints it"),
               r.warnings.join("; "))
        const states = ThemeTestHelper.parse(doc({ button: { primary: { backgroundHover: "#202020",
                                                                        border: "#202020" } } }, null, gradients))
        verify(hasWarning(states, "'components.button.primary.backgroundHover' doesn't show"), states.warnings.join("; "))
        verify(hasWarning(states, "'components.button.primary.border' doesn't show"), states.warnings.join("; "))
        const c = ThemeTestHelper.componentsOf(doc({ button: { background: "#202020" } }, null, gradients))
        same(c.button.primary.text, ThemeTestHelper.parse(doc({}, null, gradients)).theme.palette.primaryForeground,
             "the gradient's label, not one for #202020")
        same(c.button.secondary.text, "#FFFFFF", "secondary still gets one for #202020")
        const own = ThemeTestHelper.parse(doc({ button: { primary: { text: "#FFFF00" } } }, null, gradients))
        verify(hasWarning(own, "'components.button.primary.text' is hard to read on 'gradients.primary'"),
               own.warnings.join("; "))
        const strict = ThemeTestHelper.parse(doc({ button: { primary: { text: "#FFFF00" } } }, null, gradients), true)
        verify(strict.errors.join("; ").indexOf("'components.button.primary.text' is hard to read on 'gradients.primary'") >= 0,
               strict.errors.join("; "))
    }

    // Under 2:1 a label can't be seen, which fails an install; an installed
    // file still loads. Above it, under the label's own minimum, it warns.
    function test_unreadable_label_fails_install() {
        const gone = doc({ button: { secondary: { background: "#333333", text: "#3A3A3A" } } })
        const strict = ThemeTestHelper.parse(gone, true)
        verify(!strict.ok)
        verify(strict.errors.join("; ").indexOf("'components.button.secondary.text' is hard to read on its background (1.1:1)") >= 0,
               strict.errors.join("; "))
        const loaded = ThemeTestHelper.parse(gone)
        verify(loaded.ok, loaded.errors.join("; "))
        verify(hasWarning(loaded, "'components.button.secondary.text' is hard to read on its background (1.1:1)"),
               loaded.warnings.join("; "))
        const dim = ThemeTestHelper.parse(doc({ button: { secondary: { background: "#333333", text: "#999999" } } }), true)
        verify(dim.ok, dim.errors.join("; "))
        verify(hasWarning(dim, "'components.button.secondary.text' is hard to read on its background (4.4:1)"),
               dim.warnings.join("; "))
        const faint = ThemeTestHelper.parse(doc({ button: { secondary: { background: "#333333", text: "#666666" } } }), true)
        verify(faint.ok, faint.errors.join("; "))
        verify(hasWarning(faint, "'components.button.secondary.text' is hard to read on its background (2.2:1)"),
               faint.warnings.join("; "))
    }

    // A label on the page, a see-through background, and what's on a card
    // are read over the page's gradient too.
    function test_labels_are_read_over_the_page_gradient() {
        const grey = { background: { type: "linear", stops: [[0, "#505050"], [1, "#505050"]] } }
        const tab = ThemeTestHelper.parse(doc({ tab: { text: "#505050" } }, { background: "#000000" }, grey), true)
        verify(!tab.ok)
        compare(tab.errors, ["'components.tab.text' is hard to read on 'gradients.background' (1.0:1)"])
        const tool = ThemeTestHelper.parse(doc({ toolButton: { text: "#505050" } }, { background: "#000000" }, grey), true)
        verify(tool.errors.indexOf("'components.toolButton.text' is hard to read on its background over 'gradients.background' (1.0:1)") >= 0,
               tool.errors.join("; "))
        const flat = ThemeTestHelper.parse(doc({ tab: { text: "#505050" } }, { background: "#000000" }), true)
        verify(flat.ok, flat.errors.join("; "))

        // Every text colour reads on the black page and the white gradient.
        const text = { background: "#000000", surface: "#000000" }
        const keys = ["text", "textSecondary", "textTertiary", "textSubtle", "error", "warning", "success", "info"]
        for (let i = 0; i < keys.length; ++i)
            text[keys[i]] = "#606060"
        const white = { background: { type: "linear", stops: [[0, "#FFFFFF"], [1, "#FFFFFF"]] } }
        const card = ThemeTestHelper.parse(doc({ card: { background: "#000000C0" } }, text, white), true)
        verify(!card.ok)
        verify(card.errors.indexOf("an app's text is hard to read on 'components.card.background' over 'gradients.background' ('palette.text', 1.6:1)") >= 0,
               card.errors.join("; "))
        verify(card.errors.join().indexOf("can't be seen") < 0, card.errors.join("; "))
    }

    // A label the theme brings is picked where its background shows: over
    // the page's gradient too. A page bar's own colour shows where the page
    // is solid, so its label is read there.
    function test_labels_are_picked_and_read_where_shown() {
        const white = { background: "#000000", primary: "#FFFFFF", primaryForeground: "#000000" }
        const keys = ["text", "textSecondary", "textTertiary", "textSubtle", "error", "warning", "success", "info"]
        for (let i = 0; i < keys.length; ++i)
            white[keys[i]] = "#FFFFFF"
        const mid = { background: { type: "linear", stops: [[0, "#767676"], [1, "#767676"]] } }
        const tool = doc({ toolButton: { background: "#FFFFFF80" } }, white, mid)
        const picked = ThemeTestHelper.parse(tool, true)
        verify(picked.ok, picked.errors.join("; "))
        same(ThemeTestHelper.componentsOf(tool).toolButton.text, "#000000", "toolButton.text")

        const fade = { background: { type: "linear", stops: [[0, "#000000"], [1, "#A0A0A0"]] } }
        const bar = ThemeTestHelper.parse(doc({ navigation: { pageBar: { background: "#FFFFFF50", text: "#FFFFFF" } } },
                                              white, fade), true)
        verify(bar.ok, bar.errors.join("; "))
        verify(hasWarning(bar, "'components.navigation.pageBar.text' is hard to read on 'gradients.background' (2.6:1)"),
               bar.warnings.join("; "))
    }

    // A hover or a press is read only where the control draws one: the page
    // bar has neither, a Primary button both.
    function test_states_are_read_only_where_drawn() {
        const grey = { type: "linear", stops: [[0, "#484848"], [1, "#484848"]] }
        const bar = ThemeTestHelper.parse(doc({ navigation: { pageBar: { text: "#000000" } } },
                                              { background: "#484848" }, { background: grey }), true)
        verify(bar.ok, bar.errors.join("; "))
        verify(hasWarning(bar, "'components.navigation.pageBar.text' is hard to read on 'gradients.background' (2.2:1)"),
               bar.warnings.join("; "))
        const button = ThemeTestHelper.parse(doc({ button: { primary: { text: "#000000" } } }, {}, { primary: grey }), true)
        verify(!button.ok)
        compare(button.errors, ["'components.button.primary.text' is hard to read on 'gradients.primary' (1.8:1)"])
    }

    // The controls' own defaults, written down, install: some are under 3:1
    // in Dark, and only what can't be seen fails.
    function test_restated_defaults_install() {
        const r = ThemeTestHelper.parse(doc({
            button: { primary: { text: "#FFFFFF" } },
            checkbox: { mark: "#FFFFFF" },
            iconButton: { info: { icon: "textMuted" }, paginator: { text: "textMuted" } },
        }), true)
        verify(r.ok, r.errors.join("; "))
    }

    // Each kind's labels follow a background it's given, as a button's do:
    // a field's text, a search's text and icon, a combo's text and press.
    function test_labels_follow_every_kinds_background() {
        const c = ThemeTestHelper.componentsOf(doc({
            field: { background: "#F0F0F0" }, search: { background: "#F0F0F0" },
            combo: { background: "#F0F0F0" }, iconButton: { background: "#F0F0F0" }
        }))
        same(c.field.text, "#000000", "field text")
        same(c.search.text, "#000000", "search text")
        same(c.search.icon, "#000000", "search icon")
        same(c.combo.text, "#000000", "combo text")
        near(c.combo.backgroundPressed, "#C0C0C0", "combo press")
        same(c.iconButton.icon, "#000000", "icon button icon")
        near(c.iconButton.backgroundHover, "#DDDDDD", "icon button hover")
        // The paginator's cells take it too; their numbers follow.
        same(c.iconButton.paginator.text, "#000000", "page numbers")
        near(c.iconButton.paginator.backgroundPressed, "#C0C0C0", "page cell press")
        const cur = ThemeTestHelper.componentsOf(doc({ iconButton: { paginator: { backgroundCurrent: "#101010" } } }))
        same(cur.iconButton.paginator.textCurrent, "#FFFFFF", "current page number")
        // Flat ones have no background to take, so keep their defaults.
        verify(c.iconButton.flat === undefined)
        // A variant takes a key set on its kind.
        const k = ThemeTestHelper.componentsOf(doc({ iconButton: { iconActive: "#FF00FF", radius: 3 } }))
        same(k.iconButton.flat.iconActive, "#FF00FF", "flat")
        same(k.iconButton.info.iconActive, "#FF00FF", "info")
        compare(k.iconButton.radius, 3)
        compare(k.iconButton.paginator.radius, 3)
    }

    // Icons and marks need 3:1, text 4.5:1: #606060 on black is 3.3:1.
    function test_icons_need_less_contrast_than_text() {
        const r = ThemeTestHelper.parse(doc({ iconButton: { background: "#000000", icon: "#606060" },
                                              field: { background: "#000000", text: "#606060" } }))
        verify(!hasWarning(r, "'components.iconButton.icon' is hard"), r.warnings.join("; "))
        verify(hasWarning(r, "'components.field.text' is hard to read on its background (3.3:1)"), r.warnings.join("; "))
        // A label on the page is checked on it.
        const page = ThemeTestHelper.parse(doc({ iconButton: { flat: { icon: "#202020" } } }, { background: "#000000" }))
        verify(hasWarning(page, "'components.iconButton.flat.icon' is hard to read on the page (1.2:1)"),
               page.warnings.join("; "))
        const cell = ThemeTestHelper.parse(doc({ iconButton: { paginator: { backgroundCurrent: "#000000",
                                                                            textCurrent: "#303030" } } }))
        verify(hasWarning(cell, "'components.iconButton.paginator.textCurrent' is hard to read on its background"),
               cell.warnings.join("; "))
        // A hover the theme sets is checked against the label it keeps.
        const hover = ThemeTestHelper.parse(doc({ toolButton: { backgroundHover: "#FFFFFF" } }))
        verify(hasWarning(hover, "'components.toolButton.text' is hard to read on its background when hovered"),
               hover.warnings.join("; "))
    }

    // A variant takes only its own keys; a kind, any of its groups'.
    function test_keys_belong_to_their_group() {
        const r = ThemeTestHelper.parse(doc({ field: { textArea: { background: "#000000" }, button: "#FFFFFF",
                                                       radius: 5000 } }))
        verify(hasWarning(r, "unknown key 'components.field.textArea.background' ignored"), r.warnings.join("; "))
        verify(!hasWarning(r, "'components.field.button' is not"), r.warnings.join("; "))
        verify(hasWarning(r, "'components.field.radius' 5000 is outside 0 to 999; clamped"), r.warnings.join("; "))
        const c = ThemeTestHelper.componentsOf(doc({ field: { button: "#FFFFFF" } }))
        same(c.field.spinBox.button, "#FFFFFF", "a spin box's buttons, from the kind")
        const strict = ThemeTestHelper.parse(doc({ search: { radius: "round" } }), true)
        compare(strict.errors[0], "'components.search.radius' is not a number")
    }

    // The primary gradient also paints a switch that's on and the fill of a
    // slider or progress bar: a colour of the theme's there doesn't show,
    // and the handle on it is checked on the gradient.
    function test_the_primary_gradient_paints_fills() {
        const gradients = { primary: { type: "linear", stops: [[0, "#FFB36B"], [1, "#FF5E8A"]] } }
        const r = ThemeTestHelper.parse(doc({ "switch": { trackChecked: "#202020", handleChecked: "#FFFF00" },
                                              slider: { fill: "#202020" }, progressBar: { fill: "#202020" } },
                                            null, gradients))
        const w = r.warnings.join("; ")
        verify(hasWarning(r, "'components.switch.trackChecked' doesn't show: 'gradients.primary' paints it"), w)
        // The handle follows the fill, so shows it, unless the theme sets one.
        verify(hasWarning(r, "'components.slider.fill' shows only in 'handle', which follows it"), w)
        const handle = ThemeTestHelper.parse(doc({ slider: { fill: "#202020", handle: "#FFFFFF" } }, null, gradients))
        verify(hasWarning(handle, "'components.slider.fill' doesn't show"), handle.warnings.join("; "))
        verify(hasWarning(r, "'components.progressBar.fill' doesn't show"), w)
        verify(hasWarning(r, "'components.switch.handleChecked' is hard to read on 'gradients.primary'"), w)
        verify(!hasWarning(r, "on its trackChecked"), w)
        // A button background on the kind is for Secondary too: no warning.
        const kind = ThemeTestHelper.parse(doc({ button: { background: "#202020" } }, null, gradients))
        verify(!hasWarning(kind, "doesn't show"), kind.warnings.join("; "))
        // Without the gradient they show, and the handle follows the track.
        const flat = ThemeTestHelper.componentsOf(doc({ "switch": { trackChecked: "#101010" } }))
        same(flat["switch"].handleChecked, "#FFFFFF", "a handle for the track")
        // Black reads on this gradient.
        const label = ThemeTestHelper.parse(doc({}, null, gradients)).theme.palette.primaryForeground
        same(label, "#000000", "the gradient's label")
        const painted = ThemeTestHelper.componentsOf(doc({ "switch": { trackChecked: "#101010" } }, null, gradients))
        same(painted["switch"].handleChecked, label, "the handle stays the gradient's label")
    }

    // A list row's title follows a background the theme gives it; its other
    // text keeps its own colour, so stays apart from the title, and warns
    // where it no longer reads.
    function test_secondary_text_is_kept_and_checked() {
        const c = ThemeTestHelper.componentsOf(doc({ listItem: { background: "#F0F0F0" } }))
        same(c.listItem.text, "#000000", "the title")
        same(c.listItem.textSecondary, ThemeRegistry.paletteOf("dark").textSecondary, "the rest")
        near(c.listItem.backgroundHover, "#DDDDDD", "hover")
        // A default at an alpha: primary at 18%.
        const primary = ThemeRegistry.paletteOf("dark").primary
        near(c.listItem.backgroundSelected, Qt.rgba(primary.r, primary.g, primary.b, 0.18), "selected")
        const r = ThemeTestHelper.parse(doc({ listItem: { background: "#F0F0F0" } }))
        verify(hasWarning(r, "'components.listItem.textSecondary' is hard to read on its background"),
               r.warnings.join("; "))
        verify(hasWarning(r, "'components.listItem.textSecondary' is hard to read on its background when hovered"),
               r.warnings.join("; "))
        verify(!hasWarning(r, "'components.listItem.text' is hard to read on its background ("), r.warnings.join("; "))
        // The derived black title is checked on the selected fill it left alone.
        verify(hasWarning(r, "'components.listItem.text' is hard to read on its backgroundSelected"),
               r.warnings.join("; "))
        // A selected row's fill is checked against the title too.
        const sel = ThemeTestHelper.parse(doc({ listItem: { backgroundSelected: "#FFFFFF" } }))
        verify(hasWarning(sel, "'components.listItem.text' is hard to read on its backgroundSelected"),
               sel.warnings.join("; "))
    }

    // Surfaces: a dialog's title and a tooltip's text follow their
    // background; a shadow's size is clamped like any length.
    function test_surfaces_follow_their_background() {
        const c = ThemeTestHelper.componentsOf(doc({ dialog: { background: "#F0F0F0" },
                                                     toolTip: { background: "#F0F0F0" },
                                                     card: { tile: { background: "#F0F0F0" } } }))
        same(c.dialog.text, "#000000", "dialog title")
        same(c.dialog.textSecondary, ThemeRegistry.paletteOf("dark").textSecondary, "dialog message kept")
        same(c.toolTip.text, "#000000", "tooltip text")
        same(c.card.tile.text, "#000000", "monogram")
        near(c.card.tile.backgroundPressed, "#C0C0C0", "tile press")
        const r = ThemeTestHelper.parse(doc({ card: { shadow: "#00000066", shadowBlur: 100, shadowOffset: -2 } }))
        verify(hasWarning(r, "'components.card.shadowBlur' 100 is outside 0 to 64; clamped"), r.warnings.join("; "))
        verify(hasWarning(r, "'components.card.shadowOffset' -2 is outside 0 to 32; clamped"), r.warnings.join("; "))
        const shadow = ThemeTestHelper.componentsOf(doc({ card: { shadow: "#00000066", shadowBlur: 100 } }))
        compare(shadow.card.shadowBlur, 64)
        compare(shadow.card.tile.shadowBlur, 64, "a variant takes the kind's")
        near(shadow.card.statCard.shadow, Qt.rgba(0, 0, 0, 0x66 / 255), "and its colour")
    }

    // The page bar follows the page: under a background gradient, a colour
    // of its own doesn't show, and its back arrow is checked on the gradient.
    // A page bar continues a page's gradient where a view paints one, and is
    // its own background where the page stays solid: its labels follow that,
    // and are checked on both.
    function test_the_background_gradient_paints_the_page_bar() {
        const gradients = { background: { type: "linear", stops: [[0, "#FFFFFF"], [1, "#F0F0F0"]] } }
        const r = ThemeTestHelper.parse(doc({ navigation: { pageBar: { background: "#202020", icon: "#FFFFFF" } } },
                                            null, gradients))
        verify(!hasWarning(r, "doesn't show"), r.warnings.join("; "))
        verify(hasWarning(r, "'components.navigation.pageBar.icon' is hard to read on 'gradients.background'"),
               r.warnings.join("; "))
        const dark = { background: { type: "linear", stops: [[0, "#101010"], [1, "#202020"]] } }
        const light = doc({ navigation: { pageBar: { background: "#F0F0F0" } } }, null, dark)
        const c = ThemeTestHelper.componentsOf(light)
        same(c.navigation.pageBar.icon, "#000000", "an arrow for the bar")
        same(c.navigation.pageBar.text, "#000000", "a title for the bar")
        const w = ThemeTestHelper.parse(light).warnings.join("; ")
        verify(w.indexOf("'components.navigation.pageBar.text' is hard to read on 'gradients.background'") >= 0, w)
        verify(w.indexOf("'components.navigation.pageBar.text' is hard to read on its background") < 0, w)
        const flat = ThemeTestHelper.componentsOf(doc({ navigation: { pageBar: { background: "#F0F0F0" } } }))
        same(flat.navigation.pageBar.icon, "#000000", "an arrow for the bar")
        same(flat.navigation.pageBar.text, "#000000", "a title for the bar")
    }

    // Each label is judged where it's drawn: a hovered segment on the
    // background, a spin box's − and + on their buttons, a flat search and a
    // hovered section on the page, a table's header over backgroundButton.
    function test_labels_are_judged_where_they_are_drawn() {
        const text = "" + Theme.palette.text   // Dark's, as the doc's
        const c = ThemeTestHelper.componentsOf(doc({
            segmented: { backgroundChecked: "#FFFFFF" },
            field: { background: "#FFFFFF", spinBox: { button: "#202020" } },
            search: { background: "#FFFFFF" }
        }))
        same(c.segmented.textChecked, "#000000", "chosen")
        same(c.segmented.textHover, text, "hovered, on the background")
        same(c.field.text, "#000000", "value")
        same(c.field.spinBox.buttonText, "#FFFFFF", "− and +")
        same(c.search.text, "#000000", "search text")
        verify(c.search.flat === undefined, "a flat search keeps its own")
        const r = ThemeTestHelper.parse(doc({ segmented: { textHover: "#303030" },
                                              search: { flat: { text: "#202020" } },
                                              navigation: { sections: { textHover: "#202020" } } },
                                            { background: "#000000" }))
        const w = r.warnings.join("; ")
        verify(hasWarning(r, "'components.segmented.textHover' is hard to read on its background"), w)
        verify(hasWarning(r, "'components.search.flat.text' is hard to read on the page"), w)
        verify(hasWarning(r, "'components.navigation.sections.textHover' is hard to read on the page"), w)
        const t = ThemeTestHelper.componentsOf(doc({ table: { headerBackground: "#00000000" } },
                                                   { background: "#000000", backgroundButton: "#FFFFFF" }))
        same(t.table.headerText, "#000000", "on the header, not the page")
    }

    // A translucent colour is read over what it's drawn on: a menu's hover
    // over the menu, a chosen segment over the control, − and + over the field.
    function test_translucent_colours_are_read_over_their_control() {
        const c = ThemeTestHelper.componentsOf(doc({
            segmented: { background: "#FFFFFF", backgroundChecked: "#00000033" },
            field: { background: "#FFFFFF", spinBox: { button: "#00000014" } }
        }))
        same(c.segmented.textChecked, "#000000", "chosen, on grey over white")
        same(c.field.spinBox.buttonText, "#000000", "− and +, on grey over white")
        const fine = ThemeTestHelper.parse(doc({ menu: { background: "#FFFFFF", text: "#000000",
                                                         backgroundHover: "#0000001A" } }))
        verify(!hasWarning(fine, "'components.menu.text'"), fine.warnings.join("; "))
        const bad = ThemeTestHelper.parse(doc({ menu: { background: "#FFFFFF", text: "#000000",
                                                        backgroundHover: "#000000B3" } }))
        verify(hasWarning(bad, "'components.menu.text' is hard to read on its background when hovered"),
               bad.warnings.join("; "))
        // A menu's own hover is the label's tint alone: the menu shows under it once.
        const glass = ThemeTestHelper.componentsOf(doc({ menu: { background: "#FFFFFF80" } }))
        same(glass.menu.text, "#000000", "on white at half over the page")
        near(glass.menu.backgroundHover, "#14000000", "black at 8%")
    }

    // A surface the theme leaves alone can still be translucent (here the
    // palette's surface, a chosen segment's and a spin box's buttons). Its
    // labels are checked again when the theme changes what's under it, in
    // the same group or, for a variant, its kind's.
    function test_inherited_translucent_surfaces_follow_what_is_under_them() {
        const glass = { surface: "#FFFFFF1A" }
        const seg = ThemeTestHelper.parse(doc({ segmented: { background: "#FFFFFF" } }, glass))
        verify(hasWarning(seg, "'components.segmented.textChecked' is hard to read on its backgroundChecked"),
               seg.warnings.join("; "))
        const spin = ThemeTestHelper.parse(doc({ field: { background: "#FFFFFF" } }, glass))
        verify(hasWarning(spin, "'components.field.spinBox.buttonText' is hard to read on its button"),
               spin.warnings.join("; "))
        // An opaque surface hides what's under it: nothing to say.
        const solid = ThemeTestHelper.parse(doc({ segmented: { background: "#FFFFFF" },
                                                  field: { background: "#FFFFFF" } }))
        verify(!hasWarning(solid, "'components.segmented.textChecked'"), solid.warnings.join("; "))
        verify(!hasWarning(solid, "'components.field.spinBox"), solid.warnings.join("; "))
    }

    function test_placeholders_are_checked() {
        const r = ThemeTestHelper.parse(doc({ field: { background: "#FFFFFF" }, search: { background: "#FFFFFF" },
                                              combo: { background: "#FFFFFF" } }))
        const w = r.warnings.join("; ")
        verify(hasWarning(r, "'components.field.placeholder' is hard to read on its background"), w)
        verify(hasWarning(r, "'components.search.placeholder' is hard to read on its background"), w)
        verify(hasWarning(r, "'components.combo.placeholder' is hard to read on its background"), w)
        // Placeholders keep the palette's: a background doesn't pick one.
        const c = ThemeTestHelper.componentsOf(doc({ field: { background: "#FFFFFF" } }))
        same(c.field.placeholder, ThemeRegistry.paletteOf("dark").textTertiary, "kept")
        const flat = ThemeTestHelper.parse(doc({ search: { flat: { placeholder: "#202020" } } },
                                               { background: "#000000" }))
        verify(hasWarning(flat, "'components.search.flat.placeholder' is hard to read on the page"),
               flat.warnings.join("; "))
        // Dark's own read: its backgrounds, set by name, are checked.
        const dark = ThemeTestHelper.parse(doc({ field: { background: "backgroundSecondary" },
                                                 search: { background: "background" },
                                                 combo: { background: "backgroundButton" } }))
        verify(!hasWarning(dark, "placeholder"), dark.warnings.join("; "))
    }

    // A phone's open search is the page bar: its 🔍, ✕, ⋯, magnifier and
    // placeholder are read on the bar. A paginator's icon is its arrows, on
    // the page, and its picker's chevron, on the picker: it's read on both.
    function test_page_bar_search_and_picker_are_read_on_their_own() {
        const c = ThemeTestHelper.componentsOf(doc({ navigation: { pageBar: { background: "#FFFFFF" } } }))
        same(c.navigation.pageBar.icon, "#000000", "🔍, ✕ and ⋯")
        same(c.navigation.pageBar.searchIcon, "#000000", "magnifier")
        const r = ThemeTestHelper.parse(doc({ navigation: { pageBar: { background: "#FFFFFF" } } }))
        verify(hasWarning(r, "'components.navigation.pageBar.placeholder' is hard to read on its background"),
               r.warnings.join("; "))
        const p = ThemeTestHelper.parse(doc({ iconButton: { paginator: { background: "#FFFFFF" } } }))
        verify(hasWarning(p, "'components.iconButton.paginator.icon' is hard to read on its background"),
               p.warnings.join("; "))
        verify(!hasWarning(p, "'components.iconButton.paginator.icon' is hard to read on the page"),
               p.warnings.join("; "))
        // Its page numbers are on their cells; the … between them on the page.
        verify(hasWarning(p, "'components.iconButton.paginator.text' is hard to read on the page"),
               p.warnings.join("; "))
    }

    // An app's content on a background is in the palette's text.
    function test_app_content_backgrounds_are_checked() {
        const r = ThemeTestHelper.parse(doc({ card: { background: "#F0F0F0" }, dialog: { background: "#202020" },
                                              navigation: { sections: { card: "#EEEEEE" } } }))
        const w = r.warnings.join("; ")
        verify(hasWarning(r, "an app's text is hard to read on 'components.card.background'"), w)
        verify(hasWarning(r, "an app's text is hard to read on 'components.card.groupBox.background'"), w)
        verify(hasWarning(r, "an app's text is hard to read on 'components.navigation.sections.card'"), w)
        verify(!hasWarning(r, "'components.dialog.background'"), w)
        const dialog = ThemeTestHelper.parse(doc({ dialog: { background: "#FFFFFF" } }))
        verify(hasWarning(dialog, "an app's text is hard to read on 'components.dialog.background'"),
               dialog.warnings.join("; "))
        const strict = ThemeTestHelper.parse(doc({ dialog: { background: "#FFFFFF" } }), true)
        verify(strict.errors.join("; ").indexOf("an app's text is hard to read on 'components.dialog.background' ('palette.text', 1.0:1)") >= 0,
               strict.errors.join("; "))
        // Above 2:1 it only warns, installing too.
        const dim = ThemeTestHelper.parse(doc({ card: { background: "#808080" } }), true)
        verify(hasWarning(dim, "an app's text is hard to read on 'components.card.background' ('palette.text', 3.9:1)"),
               dim.warnings.join("; "))
        verify(dim.errors.join("; ").indexOf("an app's text") < 0, dim.errors.join("; "))
    }

    property var componentsOnPaletteChange: null
    Connections {
        target: ThemeRegistry
        function onPaletteChanged() {
            tc.componentsOnPaletteChange = ThemeRegistry.components
        }
    }
    SignalSpy { id: componentsSpy; target: ThemeRegistry; signalName: "componentsChanged" }

    // A switch sets the styles with the palette, before saying either changed.
    function test_styles_switch_with_the_theme() {
        ThemeManager.select("dark")
        componentsSpy.clear()
        verify(ThemeManager.select("test.styled"))
        compare(componentsSpy.count, 1)
        compare(componentsOnPaletteChange.button.radius, 999)
        compare(ThemeRegistry.componentsOf("test.styled").button.radius, 999)
        compare(Object.keys(ThemeRegistry.componentsOf("dark")).length, 0)
        verify(ThemeManager.select("dark"))
        compare(componentsSpy.count, 2)
        compare(Object.keys(ThemeRegistry.components).length, 0)
    }
}
