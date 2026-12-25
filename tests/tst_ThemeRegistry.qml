import QtQuick
import QtTest

import Logos.Theme
import LogosTests

// main.cpp gives the store tests/fixtures/themes, and registers ThemeManager
// (the host's object, installing into a throwaway directory) and
// ThemeTestHelper.
TestCase {
    id: tc
    name: "ThemeRegistry"

    function initTestCase() {
        ThemeTestHelper.clearInstalled()
    }

    function cleanupTestCase() {
        ThemeManager.select("dark")
        ThemeTestHelper.clearInstalled()
    }

    // Each test installs into an empty folder: a second install of an id
    // needs the user's go.
    function init() {
        ThemeTestHelper.clearInstalled()
    }

    function findTheme(id) {
        var list = ThemeRegistry.themes
        for (var i = 0; i < list.length; ++i)
            if (list[i].id === id)
                return list[i]
        return null
    }

    function minimalDoc(extra) {
        var doc = { formatVersion: 1, id: "test.doc", name: "Doc", author: "tests", mode: "dark" }
        for (var k in extra)
            doc[k] = extra[k]
        return JSON.stringify(doc)
    }

    // ----- colour names -----

    // Both ways: a colour added to DarkTheme.qml must be added to the list too.
    function test_palette_tokens_match_dark_theme() {
        var tokens = ThemeRegistry.paletteTokens
        var darkColours = []
        for (var key in Theme.darkTheme) {
            var v = Theme.darkTheme[key]
            if (v !== null && typeof v === "object" && v.hslHue !== undefined)
                darkColours.push(key)
        }
        compare(darkColours.slice().sort(), tokens.slice().sort())
    }

    // A host's own themes in Qt resources, as the storybook's examples:
    // read as files are, though the system can't open them.
    function test_a_theme_in_qt_resources_is_listed() {
        verify(findTheme("test.bundled") !== null, "listed")
        verify(ThemeManager.select("test.bundled"))
        compare(Theme.palette.background.toString(), "#101820")
        ThemeManager.select("dark")
    }

    // ----- parsing -----

    function test_minimal_document_is_valid() {
        var r = ThemeTestHelper.parse(minimalDoc({}))
        verify(r.ok, r.errors.join("; "))
        compare(r.theme.id, "test.doc")
        compare(Object.keys(r.theme.palette).length, 0)
    }

    function test_rgba_is_css_order() {
        var r = ThemeTestHelper.parse(minimalDoc({ palette: { scrim: "#FF000080" } }))
        verify(r.ok)
        var c = r.theme.palette.scrim
        compare(c.r, 1)
        compare(c.g, 0)
        fuzzyCompare(c.a, 128 / 255, 0.001)
    }

    function test_bad_values_are_dropped_with_warnings() {
        var r = ThemeTestHelper.parse(minimalDoc({
            palette: { text: "red", background: "#12345", notAToken: "#000000", surface: 7 },
            extra: 1
        }))
        verify(r.ok)
        compare(Object.keys(r.theme.palette).length, 0)
        compare(r.warnings.length, 5, r.warnings.join("; "))
    }

    function test_unsupported_sections_warn() {
        var r = ThemeTestHelper.parse(minimalDoc({ radius: { scale: 0 }, typography: {}, spacing: {} }))
        verify(r.ok)
        compare(r.warnings.length, 3, r.warnings.join("; "))
        verify(r.warnings.join(" ").indexOf("isn't supported yet") >= 0)
    }

    function test_derived_tokens_follow_their_source() {
        var r = ThemeTestHelper.parse(minimalDoc({ palette: { primary: "#336699" } }))
        var border = r.theme.palette.primaryBorder
        compare(border.r, r.theme.palette.primary.r)
        fuzzyCompare(border.a, 0.4, 0.01)
    }

    // logos-basecamp#546: Dark's white label was 1.4:1 on a light primary.
    function test_primary_foreground_reads_on_primary() {
        function fg(palette) {
            return ThemeTestHelper.parse(minimalDoc({ palette: palette })).theme.palette.primaryForeground
        }
        compare(fg({ primary: "#CBA6F7" }).toString(), "#000000")   // light: black
        compare(fg({ primary: "#C8460F" }).toString(), "#ffffff")   // dark: white
        compare(fg({ primary: "#CBA6F7", primaryForeground: "#11111B" }).toString(), "#11111b")
        compare(fg({ background: "#000000" }), undefined)           // no primary: Dark's
        verify(Qt.colorEqual(ThemeRegistry.paletteOf("dark").primaryForeground, "#FFFFFF"))
    }

    function test_rejects_invalid_documents() {
        var cases = [
            "",
            "{ not json",
            "[1, 2, 3]",
            JSON.stringify({ id: "test.x", name: "X", author: "a", mode: "dark" }),
            minimalDoc({ id: "../../etc" }),
            minimalDoc({ id: "Upper.Case" }),
            minimalDoc({ id: "nodot" }),
            minimalDoc({ id: "dark" }),
            minimalDoc({ mode: "sepia" }),
            minimalDoc({ name: "" }),
            minimalDoc({ author: "x".repeat(41) }),
            // Names are drawn by controls that auto-detect rich text.
            minimalDoc({ name: "<img src=x>" }),
            minimalDoc({ author: "a & b" }),
            minimalDoc({ name: "line\nbreak" }),
        ]
        for (var i = 0; i < cases.length; ++i) {
            var r = ThemeTestHelper.parse(cases[i])
            verify(!r.ok, "case " + i + " should be rejected: " + cases[i])
            verify(r.errors.length > 0)
        }
    }

    // Names can't pose as another: invisible, direction-changing and
    // line-breaking characters, a built-in's name, and when installing,
    // Logos's author name and id prefix.
    function test_names_cant_pose_as_another() {
        var refused = [
            minimalDoc({ name: "Ocean\u202Eevil" }),
            minimalDoc({ name: "Da\u200Brk" }),
            minimalDoc({ author: "Logos\u2028Team" }),
            minimalDoc({ author: "a\u2029b" }),
            minimalDoc({ name: "Dark" }),
            minimalDoc({ name: " dARK " }),
            minimalDoc({ name: "Dark\u00A0" }),
            minimalDoc({ name: "D ark" }),
            // Blank-looking letters, and a variation selector, which shows nothing alone.
            minimalDoc({ name: "Dark\u3164" }),
            minimalDoc({ name: "D\u034Fark" }),
            minimalDoc({ name: "Dark\u2800" }),
            minimalDoc({ name: "Dark\u115F" }),
            minimalDoc({ name: "Dark\u180B" }),
            minimalDoc({ name: "Dark\uFE0F" }),
            minimalDoc({ name: "Da\u200Drk" }),
            // Code points kept for invisible characters to come, drawn as nothing.
            minimalDoc({ name: "Dark\uFFF0" }),
            minimalDoc({ name: "Dark\u2065" }),
            minimalDoc({ name: "Dark\uDB40\uDC80" }),
            minimalDoc({ name: "Dark\uDB40\uDDF0" }),
            // Nothing that shows; fullwidth letters.
            minimalDoc({ name: "\u200D\u200C" }),
            minimalDoc({ name: "\uFE0F" }),
            minimalDoc({ name: "\uFF24\uFF41\uFF52\uFF4B" }),
        ]
        for (var i = 0; i < refused.length; ++i) {
            var r = ThemeTestHelper.parse(refused[i])
            verify(!r.ok, "case " + i + " should be refused: " + refused[i])
        }
        // A lone surrogate, as JSON can carry it.
        var lone = ThemeTestHelper.parse('{"formatVersion":1,"id":"test.doc","name":"X\\ud800","author":"tests","mode":"dark"}')
        verify(!lone.ok, "a lone surrogate")
        verify(ThemeTestHelper.parse(minimalDoc({ name: "Darker" })).ok)
        verify(ThemeTestHelper.parse(minimalDoc({ name: "Café Ünïcode" })).ok)
        // Emoji and scripts that need a joiner.
        verify(ThemeTestHelper.parse(minimalDoc({ name: "Dev \uD83D\uDC68\u200D\uD83D\uDCBB" })).ok)
        verify(ThemeTestHelper.parse(minimalDoc({ name: "\u0645\u06CC\u200C\u062E\u0648\u0627\u0645" })).ok)
        verify(ThemeTestHelper.parse(minimalDoc({ name: "Ocean \u2764\uFE0F" })).ok)

        // Only installing keeps them for Logos's own themes.
        var logos = [minimalDoc({ author: "Logos" }), minimalDoc({ author: " logos" }),
                     minimalDoc({ author: "Lo gos" }), minimalDoc({ author: "Logos\uFE0F" }),
                     minimalDoc({ author: "\uFF2C\uFF4F\uFF47\uFF4F\uFF53" }),
                     minimalDoc({ id: "logos.ocean" })]
        for (var j = 0; j < logos.length; ++j) {
            var strict = ThemeTestHelper.parse(logos[j], true)
            verify(!strict.ok, "installing case " + j + ": " + logos[j])
            verify(strict.errors.join(" ").indexOf("reserved") >= 0, strict.errors.join("; "))
            verify(ThemeTestHelper.parse(logos[j]).ok, "loading case " + j)
        }
        verify(ThemeTestHelper.parse(minimalDoc({ id: "logosfan.ocean", author: "Logos fan" }), true).ok)
    }

    // A host shows warnings under its own heading: at most 20, and an
    // unknown key only as letters, digits and _$.- , cut at 32.
    function test_warnings_are_capped_and_keys_cleaned() {
        var many = { formatVersion: 1, id: "test.doc", name: "Doc", author: "tests", mode: "dark" }
        for (var i = 0; i < 6000; ++i)
            many["k" + i] = 1
        var r = ThemeTestHelper.parse(JSON.stringify(many))
        verify(r.ok, r.errors.join("; "))
        compare(r.warnings.length, 20)
        compare(r.warnings[19], "and 5981 more")

        var words = ThemeTestHelper.parse(minimalDoc({
            "Your wallet is at risk.\nVisit evil.example now": 1,
            palette: { "Call\u202E 555-0100": "#FFFFFF" },
        }))
        compare(words.warnings.length, 2, words.warnings.join("; "))
        verify(hasWarning(words, "unknown key 'Your?wallet?is?at?risk.?Visit?ev...' ignored"), words.warnings.join("; "))
        verify(hasWarning(words, "unknown colour 'palette.Call??555-0100' ignored"), words.warnings.join("; "))

        var bad = {}
        var tokens = ThemeRegistry.paletteTokens
        for (var t = 0; t < tokens.length; ++t)
            bad[tokens[t]] = "nope"
        var strict = ThemeTestHelper.parse(minimalDoc({ palette: bad }), true)
        compare(strict.errors.length, 20)
        compare(strict.errors[19], "and " + (tokens.length - 19) + " more")
    }

    function test_rejects_oversized_document() {
        var r = ThemeTestHelper.parse(minimalDoc({ padding: "x".repeat(70 * 1024) }))
        verify(!r.ok)
    }

    function test_format_version_must_be_whole() {
        verify(!ThemeTestHelper.parse(minimalDoc({ formatVersion: 1.2 })).ok)
        verify(!ThemeTestHelper.parse(minimalDoc({ formatVersion: "1" })).ok)
        verify(!ThemeTestHelper.parse(minimalDoc({ formatVersion: 0 })).ok)
    }

    function test_strict_refuses_a_palette_that_is_not_an_object() {
        var doc = minimalDoc({ palette: "not-an-object" })
        verify(!ThemeTestHelper.parse(doc, true).ok)
        verify(ThemeTestHelper.parse(doc).ok)
    }

    function test_strict_refuses_bad_colour_values() {
        var doc = minimalDoc({ palette: { surface: "red", notAToken: "#000000" } })
        var strict = ThemeTestHelper.parse(doc, true)
        verify(!strict.ok)
        verify(strict.errors.join(" ").indexOf("palette.surface") >= 0)
        // Unknown names stay warnings, so a theme for a newer format installs.
        verify(strict.errors.join(" ").indexOf("notAToken") < 0)
        verify(ThemeTestHelper.parse(doc).ok)
    }

    // Gaps are filled from Dark, which would be unreadable in a light theme.
    function test_light_theme_must_set_every_colour() {
        var partial = ThemeTestHelper.parse(minimalDoc({ mode: "light",
                                                         palette: { background: "#FFFFFF" } }))
        verify(!partial.ok)
        verify(partial.errors.join(" ").indexOf("missing") >= 0)

        var full = {}
        var tokens = ThemeRegistry.paletteTokens
        for (var i = 0; i < tokens.length; ++i)
            full[tokens[i]] = "#EEEEEE"
        delete full.primaryBorder          // derived from primary
        delete full.borderTertiaryMuted    // derived from borderTertiary
        delete full.primaryForeground      // derived from primary
        var r = ThemeTestHelper.parse(minimalDoc({ mode: "light", palette: full }))
        verify(r.ok, r.errors.join("; "))
    }

    function test_newer_format_still_loads() {
        var r = ThemeTestHelper.parse(minimalDoc({ formatVersion: 2, palette: { text: "#000000" } }))
        verify(r.ok)
        verify(r.warnings.join(" ").indexOf("newer") >= 0)
        compare(r.theme.palette.text.r, 0)
    }

    // ----- discovery -----

    function test_discovers_valid_themes_only() {
        verify(findTheme("test.partial"), "test.partial not found")
        // 00-imported also says test.partial and sorts first, but a theme's
        // folder must be named after its id, so it can't shadow the real one.
        compare(findTheme("test.partial").name, "Test Partial")
        verify(!findTheme("test.broken"))
        verify(!findTheme("dark"))
        // Symlinked theme folders are skipped.
        verify(!findTheme("test.outside"))
    }

    // ----- built-in themes -----

    readonly property var builtinIds: ["logos.light", "logos.high-contrast"]

    // Light and High contrast ship in the library, listed before any other
    // theme and marked built in, so Settings offers no Remove for them.
    function test_builtin_themes_are_listed_first() {
        var light = findTheme("logos.light")
        verify(light, "logos.light not found")
        compare(light.name, "Light")
        compare(light.mode, "light")
        verify(light.builtin)
        var contrast = findTheme("logos.high-contrast")
        verify(contrast, "logos.high-contrast not found")
        compare(contrast.mode, "dark")
        verify(contrast.builtin)
        verify(!findTheme("test.partial").builtin)

        compare(Theme.themeInfo["logos.light"].builtin, true)
        compare(Theme.themeInfo["logos.high-contrast"].builtin, true)
        compare(Theme.themeInfo["test.partial"].builtin, false)
        var names = Theme.themeNames
        // In this order, not their folders' (high-contrast before light).
        compare(names.slice(0, 3), ["dark"].concat(builtinIds))
        verify(names.indexOf("test.partial") > 2)
    }

    // Loading is lenient: a typo in a shipped file would drop that colour
    // silently (or all of Light). Nothing to warn about, then, and strictly
    // too, under an id and author installing allows: it keeps `logos.` and
    // `Logos` for these.
    function test_builtin_files_are_clean() {
        for (var i = 0; i < builtinIds.length; ++i) {
            var doc = ThemeTestHelper.builtinDocument(builtinIds[i])
            verify(doc.length > 0, builtinIds[i] + " is not in the library")
            var r = ThemeTestHelper.parse(doc)
            verify(r.ok, builtinIds[i] + ": " + r.errors.join("; "))
            compare(r.warnings.length, 0, builtinIds[i] + ": " + r.warnings.join("; "))
            compare(r.theme.id, builtinIds[i])
            compare(r.theme.author, "Logos")

            var other = JSON.parse(doc)
            other.id = "test.builtin"
            other.author = "tests"
            var strict = ThemeTestHelper.parse(JSON.stringify(other), true)
            verify(strict.ok, builtinIds[i] + ": " + strict.errors.join("; "))
            compare(strict.warnings.length, 0, builtinIds[i] + ": " + strict.warnings.join("; "))
        }
    }

    // fixtures/themes has its own logos.high-contrast; the built-in one wins.
    function test_builtin_themes_cannot_be_replaced() {
        compare(findTheme("logos.high-contrast").name, "High contrast")
        compare(ThemeRegistry.paletteOf("logos.high-contrast").background.toString(), "#000000")
        var r = ThemeManager.install(installPath("builtin.theme.json"))
        verify(!r.ok)
        verify(r.errors.join(" ").indexOf("logos.light") >= 0)
        compare(Theme.themeInfo["logos.light"].name, "Light")
    }

    function test_builtin_themes_cannot_be_removed() {
        for (var i = 0; i < builtinIds.length; ++i) {
            var r = ThemeManager.remove(builtinIds[i])
            verify(!r.ok, builtinIds[i])
            verify(r.errors.join(" ").indexOf("built in") >= 0)
            verify(findTheme(builtinIds[i]))
        }
    }

    // High contrast sets only what differs; the rest is Dark's.
    function test_high_contrast_falls_back_to_dark() {
        verify(ThemeManager.select("logos.high-contrast"))
        verify(Theme.isDark)
        compare(Theme.palette.background.toString(), "#000000")
        verify(Qt.colorEqual(Theme.palette.success, Theme.darkTheme.success))
        verify(Qt.colorEqual(Theme.palette.text, Theme.darkTheme.text))
        verify(ThemeManager.select("logos.light"))
        verify(!Theme.isDark)
        ThemeManager.select("dark")
    }

    // Recessed is the darkest of the three surfaces, as in Dark; what the
    // segmented control and the paginator draw on it still reads.
    function test_high_contrast_recessed_surface() {
        var p = ThemeRegistry.paletteOf("logos.high-contrast")
        verify(p.surfaceRecessed.hslLightness < p.surface.hslLightness)
        verify(p.surfaceRecessed.hslLightness < p.surfaceRaised.hslLightness)
        var text = ["text", "textSubtle", "textMuted"]
        for (var i = 0; i < text.length; ++i)
            verify(contrast(p[text[i]], p.surfaceRecessed) >= 7, text[i])
        var borders = ["border", "borderStrong", "focus"]
        for (var j = 0; j < borders.length; ++j)
            verify(contrast(p[borders[j]], p.surfaceRecessed) >= 3, borders[j])
    }

    // The paginator as it draws itself: the current page's number and the
    // others' read, the current cell stands apart from the others, and the
    // focus ring shows beside all it can be next to, on the current page's
    // cell too.
    function test_builtin_themes_paginator_data() {
        return [
            { tag: "light", id: "logos.light", min: 4.5 },
            { tag: "high-contrast", id: "logos.high-contrast", min: 7 },
        ]
    }

    function test_builtin_themes_paginator(data) {
        verify(ThemeManager.select(data.id))
        var c = Theme.controls.iconButton.paginator
        var page = Theme.palette.background, surface = Theme.palette.surface
        var pairs = [
            ["current number", c.textCurrent, c.backgroundCurrent, data.min],
            ["number", c.text, c.background, 4.5],
            ["number, pressed", c.text, c.backgroundPressed, 4.5],
            ["number on the page", c.text, page, 4.5],
            ["current cell beside the others", c.backgroundCurrent, c.background, 3],
            ["ring on the current cell", c.borderActive, c.backgroundCurrent, 3],
            ["ring on a cell", c.borderActive, c.background, 3],
            ["ring on the page", c.borderActive, page, 3],
            ["ring on a surface", c.borderActive, surface, 3],
        ]
        // Measured before switching back: the colours follow the theme.
        var ratios = pairs.map(function(p) { return contrast(composite(p[1], p[2]), p[2]) })
        ThemeManager.select("dark")
        for (var i = 0; i < pairs.length; ++i)
            verify(ratios[i] >= pairs[i][3], pairs[i][0] + ": " + ratios[i].toFixed(2) + ":1, under "
                   + pairs[i][3] + ":1")
    }

    // `c` drawn over `ground`, for translucent colours.
    function composite(c, ground) {
        return { r: c.r * c.a + ground.r * (1 - c.a), g: c.g * c.a + ground.g * (1 - c.a),
                 b: c.b * c.a + ground.b * (1 - c.a) }
    }

    // WCAG contrast of two opaque colours.
    function contrast(a, b) {
        function channel(c) {
            return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4)
        }
        function luminance(c) {
            return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b)
        }
        var la = luminance(a), lb = luminance(b)
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
    }

    // What the built-in themes are for: Light's text reads at WCAG AA
    // (4.5:1), High contrast's at AAA (7:1), on the backgrounds and surfaces
    // most text sits on, and so does a primary button's label in every state.
    function test_builtin_themes_contrast_data() {
        var light = ["text", "textSecondary", "textSubtle", "textTertiary",
                     "primary", "primaryHover", "success", "error", "warning", "info"]
        return [
            { tag: "light", id: "logos.light", min: 4.5, text: light,
              grounds: ["background", "backgroundSecondary", "surface", "surfaceRaised"] },
            { tag: "high-contrast", id: "logos.high-contrast", min: 7,
              text: light.concat(["textPlaceholder", "textMuted"]),
              grounds: ["background", "backgroundSecondary", "surface", "surfaceRaised"] },
        ]
    }

    function test_builtin_themes_contrast(data) {
        var p = ThemeRegistry.paletteOf(data.id)
        for (var i = 0; i < data.text.length; ++i) {
            for (var j = 0; j < data.grounds.length; ++j) {
                var ratio = contrast(p[data.text[i]], p[data.grounds[j]])
                verify(ratio >= data.min, data.text[i] + " on " + data.grounds[j] + ": "
                       + ratio.toFixed(2) + ":1, under " + data.min + ":1")
            }
        }
        // High contrast's body text stays at 7:1 on every ground, hover and
        // pressed included.
        if (data.id === "logos.high-contrast") {
            var body = ["text", "textSecondary", "textSubtle", "textTertiary"]
            var all = ThemeRegistry.paletteTokens.filter(function(t) {
                return t.indexOf("background") === 0 || t.indexOf("surface") === 0
                       || t === "hover" || t === "pressed"
            })
            for (var b = 0; b < body.length; ++b) {
                for (var g = 0; g < all.length; ++g) {
                    var ground = composite(p[all[g]], p.background)
                    var r = contrast(p[body[b]], ground)
                    verify(r >= 7, body[b] + " on " + all[g] + ": " + r.toFixed(2) + ":1, under 7:1")
                }
            }
        }
        var states = ["primary", "primaryHover", "primaryPressed"]
        for (var k = 0; k < states.length; ++k) {
            var label = contrast(p.primaryForeground, p[states[k]])
            verify(label >= data.min, "primaryForeground on " + states[k] + ": "
                   + label.toFixed(2) + ":1, under " + data.min + ":1")
        }
    }

    // ----- Theme.qml -----

    function test_dark_is_the_default() {
        ThemeManager.select("dark")
        compare(Theme.currentTheme, "dark")
        verify(Theme.isDark)
        var tokens = ThemeRegistry.paletteTokens
        for (var i = 0; i < tokens.length; ++i)
            verify(Qt.colorEqual(Theme.palette[tokens[i]], Theme.darkTheme[tokens[i]]), tokens[i])
    }

    // ThemeStore has its own copy of Dark, for hosts painting in C++, and
    // DarkTheme.qml stays for loading from source: the two must not drift.
    function test_store_dark_equals_dark_theme_qml() {
        var dark = ThemeRegistry.paletteOf("dark")
        var tokens = ThemeRegistry.paletteTokens
        for (var i = 0; i < tokens.length; ++i) {
            var t = tokens[i]
            verify(Qt.colorEqual(dark[t], Theme.darkTheme[t]),
                   t + ": store " + dark[t] + ", DarkTheme.qml " + Theme.darkTheme[t])
        }
        // An unknown theme is Dark.
        verify(Qt.colorEqual(ThemeRegistry.paletteOf("nobody.nothing").background,
                             Theme.darkTheme.background))
    }

    // A host painting in C++ reads ThemeStore::color(); it must agree with QML.
    function test_cpp_colours_follow_the_current_theme() {
        var tokens = ThemeRegistry.paletteTokens
        var themes = ["dark", "logos.light", "logos.high-contrast", "test.partial", "test.light"]
        for (var j = 0; j < themes.length; ++j) {
            verify(ThemeManager.select(themes[j]))
            for (var i = 0; i < tokens.length; ++i)
                verify(Qt.colorEqual(ThemeTestHelper.storeColor(tokens[i]), Theme.palette[tokens[i]]),
                       themes[j] + "." + tokens[i])
        }
        compare(ThemeTestHelper.storeColor("text").toString(), "#171717")
        ThemeManager.select("dark")
        compare(ThemeTestHelper.storeColor("text").toString(), "#ffffff")
    }

    SignalSpy { id: paletteSpy; target: ThemeRegistry; signalName: "paletteChanged" }
    SignalSpy { id: savedSpy; target: ThemeManager; signalName: "savedChanged" }

    // Reinstalling the current theme changes its colours without a switch.
    function test_palette_changed_on_switch_and_reinstall() {
        ThemeManager.select("dark")
        paletteSpy.clear()
        verify(ThemeManager.select("test.partial"))
        compare(paletteSpy.count, 1)
        ThemeManager.select("dark")

        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        verify(ThemeManager.select("test.installed"))
        paletteSpy.clear()
        verify(ThemeManager.install(installPath("good-v2.theme.json"), "test.installed").ok)
        compare(paletteSpy.count, 1)
        compare(ThemeTestHelper.storeColor("background").toString(), "#102438")
        ThemeManager.select("dark")
        verify(ThemeManager.remove("test.installed").ok)
    }

    // Apps have read Theme.palette.colors (it was DarkTheme.qml's); it stays,
    // under every theme, as Theme.colors.
    function test_palette_keeps_colors_for_apps() {
        var themes = ["dark", "test.partial"]
        for (var j = 0; j < themes.length; ++j) {
            verify(ThemeManager.select(themes[j]))
            verify(Qt.colorEqual(Theme.palette.colors.gray900, Theme.colors.gray900), themes[j])
            var c = Theme.palette.colors.getColor(Theme.palette.text, 0.5)
            fuzzyCompare(c.a, 0.5, 0.01)
        }
        ThemeManager.select("dark")
    }

    function test_select_installed_theme() {
        verify(ThemeManager.select("test.light"))
        compare(Theme.currentTheme, "test.light")
        verify(!Theme.isDark)
        compare(Theme.palette.background.toString(), "#fafafa")
        compare(Theme.themeInfo["test.light"].author, "tests")
        verify(Theme.themeNames.indexOf("test.light") >= 0)
        ThemeManager.select("dark")
    }

    function test_partial_theme_falls_back_per_colour() {
        ThemeManager.select("test.partial")
        compare(Theme.palette.text.toString(), "#112233")
        // "surface": "red" was dropped while loading, so it comes from dark.
        compare(Theme.palette.surface, Theme.darkTheme.surface)
        compare(Theme.palette.info, Theme.darkTheme.info)
        ThemeManager.select("dark")
    }

    function test_unknown_theme_is_refused() {
        ThemeManager.select("dark")
        verify(!ThemeManager.select("nobody.nothing"))
        compare(Theme.currentTheme, "dark")
        compare(ThemeTestHelper.savedTheme(), "dark")
    }

    // In the host's directory, never the app's own settings: an isolated
    // instance (Basecamp's --user-dir) must not share it.
    // There is only one copy of the design system here: the store says so.
    function test_store_is_registered_once() {
        verify(ThemeTestHelper.storeIsRegistered())
    }

    function test_choice_is_saved_in_the_hosts_directory() {
        ThemeManager.select("test.partial")
        compare(ThemeTestHelper.savedTheme(), "test.partial")
        ThemeManager.select("dark")
        compare(ThemeTestHelper.savedTheme(), "dark")
        verify(!ThemeTestHelper.appSettingsHaveTheme())
    }

    // ----- preview -----

    // Tried, not kept: every view shows it, and a restart (which reads the
    // saved choice) goes back.
    function test_a_preview_shows_without_saving() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        verify(ThemeManager.preview("test.installed"))
        compare(ThemeRegistry.current, "test.installed")
        compare(Theme.currentTheme, "test.installed")
        compare(ThemeTestHelper.fromOtherEngine("current"), "test.installed")
        compare(ThemeTestHelper.savedTheme(), "dark")
        ThemeManager.endPreview()
        compare(Theme.currentTheme, "dark")
        compare(ThemeTestHelper.fromOtherEngine("current"), "dark")
        compare(ThemeTestHelper.savedTheme(), "dark")
        ThemeTestHelper.closeOtherEngine()
    }

    function test_select_keeps_a_preview() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        ThemeManager.preview("test.installed")
        verify(ThemeManager.select("test.installed"))
        compare(ThemeTestHelper.savedTheme(), "test.installed")
        ThemeManager.endPreview()
        compare(Theme.currentTheme, "test.installed")
        ThemeManager.select("dark")
    }

    function test_selecting_another_theme_ends_a_preview() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        ThemeManager.preview("test.installed")
        ThemeManager.select("test.partial")
        ThemeManager.endPreview()
        compare(Theme.currentTheme, "test.partial")
        ThemeManager.select("dark")
    }

    function test_an_unknown_theme_is_not_previewed() {
        verify(!ThemeManager.preview("test.nowhere"))
        compare(Theme.currentTheme, "dark")
    }

    // Removed or gone from the folder, a previewed theme leaves the saved
    // choice alone, and doesn't come back when it is installed again.
    function test_a_previewed_theme_that_goes_ends_the_preview_data() {
        return [ { tag: "removed", byHand: false }, { tag: "deleted by hand", byHand: true } ]
    }
    function test_a_previewed_theme_that_goes_ends_the_preview(data) {
        ThemeManager.select("test.partial")
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        ThemeManager.preview("test.installed")
        if (data.byHand)
            ThemeTestHelper.clearInstalled()
        else
            verify(ThemeManager.remove("test.installed").ok)
        compare(Theme.currentTheme, "test.partial")
        compare(ThemeTestHelper.savedTheme(), "test.partial")
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        compare(Theme.currentTheme, "test.partial")
        ThemeManager.select("dark")
    }

    function test_removing_the_saved_theme_while_previewing_goes_to_dark() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        ThemeManager.select("test.installed")
        ThemeManager.preview("test.partial")
        verify(ThemeManager.remove("test.installed").ok)
        compare(Theme.currentTheme, "dark")
        compare(ThemeTestHelper.savedTheme(), "dark")
        compare(ThemeManager.saved, "dark")
    }

    // What a host's Settings reads to know which theme is kept.
    function test_saved_is_the_kept_theme_whatever_is_previewed() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        savedSpy.clear()
        compare(ThemeManager.saved, "dark")
        verify(ThemeManager.preview("test.installed"))
        compare(ThemeManager.saved, "dark")
        compare(savedSpy.count, 0, "a preview saves nothing")
        verify(ThemeManager.select("test.installed"))
        compare(ThemeManager.saved, "test.installed")
        compare(savedSpy.count, 1)
        verify(ThemeManager.select("test.installed"))
        compare(savedSpy.count, 1, "the same again changes nothing")
        verify(ThemeManager.select("dark"))
        compare(ThemeManager.saved, "dark")
        compare(savedSpy.count, 2)
    }

    // Basecamp has one QML engine per view; all of them must follow a switch.
    function test_other_engine_follows_a_switch() {
        compare(ThemeTestHelper.fromOtherEngine("current"), "dark")
        ThemeManager.select("test.partial")
        compare(ThemeTestHelper.fromOtherEngine("current"), "test.partial")
        compare(ThemeTestHelper.fromOtherEngine("background").toString(), "#ffffff")
        ThemeManager.select("dark")
        compare(ThemeTestHelper.fromOtherEngine("current"), "dark")
        ThemeTestHelper.closeOtherEngine()
    }

    // ----- readability -----

    function hasError(r, text) {
        return r.errors.join("\n").indexOf(text) >= 0
    }

    // Text the colour of the page hides every label, the host's settings
    // included: installing fails. An installed file still loads, with a
    // warning, as a bad colour does.
    function test_unreadable_text_fails_install() {
        var doc = minimalDoc({ palette: { text: "#171717" } })
        var strict = ThemeTestHelper.parse(doc, true)
        verify(!strict.ok)
        verify(hasError(strict, "'palette.text' can't be seen on 'palette.background' (1.0:1)"),
               strict.errors.join("; "))
        var loaded = ThemeTestHelper.parse(doc)
        verify(loaded.ok, loaded.errors.join("; "))
        verify(hasWarning(loaded, "'palette.text' can't be seen on 'palette.background' (1.0:1)"),
               loaded.warnings.join("; "))
    }

    function test_install_refuses_unreadable_text() {
        var path = ThemeTestHelper.outside("blank.theme.json")
        verify(ThemeTestHelper.writeFile(path, minimalDoc({ id: "test.blank", palette: { text: "#171717" } })))
        var r = ThemeManager.install(ThemeTestHelper.url(path))
        verify(!r.ok)
        verify(hasError(r, "'palette.text' can't be seen on 'palette.background'"), r.errors.join("; "))
        verify(!findTheme("test.blank"))
        compare(ThemeTestHelper.installedEntries(), [])
    }

    // A page with alpha shows whatever is behind the window: it is read over
    // every backdrop, black, white and the greys between.
    function test_translucent_page_is_read_over_any_backdrop() {
        var overWhite = ThemeTestHelper.parse(minimalDoc({ palette: { background: "#00000010" } }), true)
        verify(hasError(overWhite, "'palette.text' can't be seen on 'palette.background' ("), overWhite.errors.join("; "))
        var overBlack = ThemeTestHelper.parse(minimalDoc({ palette: { background: "#FFFFFF10", text: "#000000" } }), true)
        verify(hasError(overBlack, "'palette.text' can't be seen on 'palette.background' ("), overBlack.errors.join("; "))
        var overGrey = ThemeTestHelper.parse(minimalDoc({ palette: { background: "#80808020", text: "#808080" } }), true)
        verify(hasError(overGrey, "'palette.text' can't be seen on 'palette.background' (1.0:1)"), overGrey.errors.join("; "))
        // Text with alpha too: over black it is #606060 (3.3:1), over white
        // #A0A0A0 (2.6:1), over #808080 the same grey.
        var faint = ThemeTestHelper.parse(minimalDoc({ palette: { background: "#00000000", text: "#808080C0" } }), true)
        verify(hasError(faint, "'palette.text' can't be seen on 'palette.background' (1.0:1)"), faint.errors.join("; "))
        var solid = ThemeTestHelper.parse(minimalDoc({ palette: { background: "#000000" } }), true)
        verify(solid.ok, solid.errors.join("; "))
        var mostly = ThemeTestHelper.parse(minimalDoc({ palette: { background: "#000000C0" } }), true)
        verify(mostly.ok, mostly.errors.join("; "))
    }

    // A card with alpha is read as it shows, over the page.
    function test_translucent_card_is_read_over_the_page() {
        var dim = ThemeTestHelper.parse(minimalDoc({ palette: { background: "#000000", surface: "#FFFFFF20" } }), true)
        verify(dim.ok, dim.errors.join("; "))
        var lit = ThemeTestHelper.parse(minimalDoc({ palette: { background: "#000000", surface: "#FFFFFFE0" } }), true)
        verify(hasError(lit, "'palette.text' can't be seen on 'palette.surface' ("), lit.errors.join("; "))
    }

    // The colours a dark theme leaves out are Dark's, read on the theme's.
    function test_dark_gaps_are_read_on_the_theme() {
        var r = ThemeTestHelper.parse(minimalDoc({ palette: { background: "#A0A0A0", text: "#000000" } }), true)
        verify(hasError(r, "'palette.textSecondary' can't be seen on 'palette.background' ("), r.errors.join("; "))
        verify(hasError(r, "'palette.text' can't be seen on 'palette.surface' ("), r.errors.join("; "))
        verify(!hasError(r, "'palette.text' can't be seen on 'palette.background'"), r.errors.join("; "))
    }

    // Segment labels (textSubtle) and the primary colour's marks and fills.
    function test_subtle_text_and_primary_must_show() {
        var subtle = ThemeTestHelper.parse(minimalDoc({ palette: { textSubtle: "#1F1F1F" } }), true)
        verify(hasError(subtle, "'palette.textSubtle' can't be seen on 'palette.surfaceRecessed' (1.0:1)"),
               subtle.errors.join("; "))
        var primary = ThemeTestHelper.parse(minimalDoc({ palette: { primary: "#171717" } }), true)
        verify(hasError(primary, "'palette.primary' can't be seen on 'palette.background' (1.0:1)"),
               primary.errors.join("; "))
    }

    // Basecamp's warnings and status chips are in the semantic colours.
    function test_semantic_colours_must_show() {
        var names = ["warning", "success", "info"]
        for (var i = 0; i < names.length; ++i) {
            var palette = {}
            palette[names[i]] = "#262626"
            var r = ThemeTestHelper.parse(minimalDoc({ palette: palette }), true)
            verify(hasError(r, "'palette." + names[i] + "' can't be seen on 'palette.backgroundSecondary' (1.0:1)"),
                   r.errors.join("; "))
        }
    }

    // Only what can't be seen fails: Dark's own colours, written down, and
    // dim ones above 2:1 install.
    function test_restated_and_dim_colours_install() {
        var kept = ThemeTestHelper.parse(minimalDoc({}), true)
        verify(kept.ok, kept.errors.join("; "))
        compare(kept.warnings, [])
        var same = ThemeTestHelper.parse(minimalDoc({ palette: { primary: "#ED7B58", primaryForeground: "#FFFFFF" } }), true)
        verify(same.ok, same.errors.join("; "))
        var dim = ThemeTestHelper.parse(minimalDoc({ palette: { primary: "#F08A6A", primaryForeground: "#FFFFFF" } }), true)
        verify(dim.ok, dim.errors.join("; "))
        var asGradient = ThemeTestHelper.parse(gradientDoc({ primary: { type: "linear", stops: [[0, "#ED7B58"], [1, "#F55702"]] } },
                                                           { primaryForeground: "#FFFFFF" }), true)
        verify(asGradient.ok, asGradient.errors.join("; "))
        var gradientOnly = ThemeTestHelper.parse(gradientDoc({ primary: { type: "linear", stops: [[0, "#4B0082"], [1, "#1E3A8A"]] } }), true)
        verify(gradientOnly.ok, gradientOnly.errors.join("; "))
        var blank = ThemeTestHelper.parse(minimalDoc({ palette: { primaryForeground: "#ED7B58" } }), true)
        verify(hasError(blank, "'palette.primaryForeground' can't be seen on 'palette.primary' (1.0:1)"),
               blank.errors.join("; "))
    }

    // Every view's text is read on the page's gradient, and through a card
    // with alpha over it. The page's own text there is the gradient's check.
    function test_text_is_read_on_the_page_gradient() {
        var grey = { type: "linear", stops: [[0, "#000000"], [1, "#A0A0A0"]] }
        var r = ThemeTestHelper.parse(gradientDoc({ background: grey }, { background: "#000000" }), true)
        verify(hasError(r, "'palette.textSecondary' can't be seen on 'gradients.background' (1.0:1)"),
               r.errors.join("; "))
        verify(!hasError(r, "'palette.text' "), r.errors.join("; "))
        verify(hasWarning(r, "'palette.text' is hard to read on 'gradients.background' at #A0A0A0"), r.warnings.join("; "))
        var card = ThemeTestHelper.parse(gradientDoc({ background: grey },
                                                     { background: "#000000", backgroundSecondary: "#FFFFFF60" }), true)
        verify(hasError(card, "'palette.text' can't be seen on 'palette.backgroundSecondary' over 'gradients.background' ("),
               card.errors.join("; "))
    }

    // ----- install -----

    function installPath(name) {
        return Qt.resolvedUrl("fixtures/install/" + name)
    }

    function test_install_valid_file_is_listed_at_once() {
        var r = ThemeManager.install(installPath("good.theme.json"))
        verify(r.ok, r.errors.join("; "))
        compare(r.id, "test.installed")
        compare(r.name, "Installed")
        verify(findTheme("test.installed"))
        ThemeManager.select("test.installed")
        compare(Theme.palette.background.toString(), "#183048")
        ThemeManager.select("dark")
    }

    // Only the theme the user agreed to replace is replaced.
    function test_reinstall_replaces_the_theme() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        ThemeManager.select("test.installed")
        var asked = ThemeManager.check(installPath("good-v2.theme.json"))
        verify(asked.ok, asked.errors.join("; "))
        compare(asked.replaces, "Installed")
        compare(asked.id, "test.installed")
        compare(asked.name, "Installed v2")
        compare(asked.author, "tests")

        var r = ThemeManager.install(installPath("good-v2.theme.json"))
        verify(!r.ok)
        compare(r.errors, ["\u201cInstalled\u201d is already installed."])
        r = ThemeManager.install(installPath("good-v2.theme.json"), "test.other")
        verify(!r.ok)
        compare(Theme.themeInfo["test.installed"].name, "Installed")
        compare(Theme.palette.background.toString(), "#183048")

        r = ThemeManager.install(installPath("good-v2.theme.json"), "test.installed")
        verify(r.ok, r.errors.join("; "))
        compare(Theme.palette.background.toString(), "#102438")
        compare(Theme.themeInfo["test.installed"].name, "Installed v2")
        compare(ThemeTestHelper.installedEntries(), ["test.installed"])
        ThemeManager.select("dark")
    }

    // Nothing is written until install, and a new id replaces nothing.
    function test_check_writes_nothing() {
        var r = ThemeManager.check(installPath("good.theme.json"))
        verify(r.ok, r.errors.join("; "))
        compare(r.replaces, "")
        verify(!findTheme("test.installed"))
        compare(ThemeTestHelper.installedEntries(), [])
        var bad = ThemeManager.check(installPath("bad-colour.theme.json"))
        verify(!bad.ok)
        verify(bad.errors.join(" ").indexOf("palette.surface") >= 0)
        compare(Object.keys(bad).sort(), ["author", "errors", "id", "name", "ok", "replaces", "warnings"])
        compare(bad.id, "")
        compare(bad.replaces, "")
    }

    // The saved choice survives, so the theme comes back if its file does.
    function test_removed_theme_shows_dark_until_it_returns() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        ThemeManager.select("test.installed")
        ThemeTestHelper.clearInstalled()
        compare(ThemeRegistry.current, "dark")
        compare(Theme.currentTheme, "dark")
        compare(ThemeTestHelper.savedTheme(), "test.installed")
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        compare(ThemeRegistry.current, "test.installed")
        ThemeManager.select("dark")
    }

    function test_install_refuses_invalid_file() {
        var r = ThemeManager.install(installPath("bad.theme.json"))
        verify(!r.ok)
        verify(r.errors.length > 0)
        verify(!findTheme("test.bad"))
    }

    function test_install_refuses_bad_colour_values() {
        var r = ThemeManager.install(installPath("bad-colour.theme.json"))
        verify(!r.ok)
        verify(r.errors.join(" ").indexOf("palette.surface") >= 0)
        verify(!findTheme("test.badcolour"))
    }

    // test.partial comes from the fixtures folder; a copy installed elsewhere
    // would never be shown.
    function test_install_refuses_an_id_from_another_folder() {
        var r = ThemeManager.install(installPath("shadowed.theme.json"))
        verify(!r.ok)
        verify(r.errors.join(" ").indexOf("test.partial") >= 0)
        compare(Theme.themeInfo["test.partial"].name, "Test Partial")
    }

    function test_remove_deletes_the_theme() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        var r = ThemeManager.remove("test.installed")
        verify(r.ok, r.errors.join("; "))
        compare(r.name, "Installed")
        verify(!findTheme("test.installed"))
    }

    // Removed on purpose, so it isn't brought back if the file is added again.
    function test_removing_the_current_theme_switches_to_dark() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        ThemeManager.select("test.installed")
        verify(ThemeManager.remove("test.installed").ok)
        compare(Theme.currentTheme, "dark")
        compare(ThemeTestHelper.savedTheme(), "dark")
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        compare(Theme.currentTheme, "dark")
        verify(ThemeManager.remove("test.installed").ok)
    }

    function test_remove_refuses_dark_unknown_and_other_folders() {
        verify(!ThemeManager.remove("dark").ok)
        verify(!ThemeManager.remove("nobody.nothing").ok)
        // test.partial comes from the fixtures folder, not the manager's.
        var r = ThemeManager.remove("test.partial")
        verify(!r.ok)
        verify(r.errors.join(" ").indexOf("built in") >= 0)
        verify(findTheme("test.partial"))
    }

    function test_install_refuses_missing_and_remote_files() {
        var missing = ThemeManager.install(installPath("nope.json"))
        verify(!missing.ok)
        compare(missing.errors, ["Can't read " + ThemeTestHelper.urlPath(installPath("nope.json"))])
        verify(!ThemeManager.install("https://example.com/theme.json").ok)
        var big = ThemeTestHelper.outside("big.theme.json")
        verify(ThemeTestHelper.writeFile(big, minimalDoc({ padding: "x".repeat(70 * 1024) })))
        compare(ThemeManager.install(ThemeTestHelper.url(big)).errors, ["The file is larger than 64 KiB."])
    }

    // ----- hostile files -----

    // The choice is saved in theme.ini beside the themes: no theme may take
    // that name.
    // Nor its lock file's (theme.ini.lock): a folder there would hang
    // every later save.
    function test_install_refuses_the_choice_files_name() {
        var ids = ["theme.ini", "theme.ini.lock", "theme.ini.lock.rmlock"]
        for (var i = 0; i < ids.length; ++i) {
            var path = ThemeTestHelper.outside("ini" + i + ".theme.json")
            verify(ThemeTestHelper.writeFile(path, minimalDoc({ id: ids[i] })))
            var r = ThemeManager.install(ThemeTestHelper.url(path))
            verify(!r.ok, ids[i])
            compare(r.errors, ["The id \u201c" + ids[i] + "\u201d is reserved."])
        }
        compare(ThemeTestHelper.installedEntries(), [])
        verify(ThemeManager.select("test.partial"))
        compare(ThemeTestHelper.savedTheme(), "test.partial")
        ThemeManager.select("dark")
    }

    // The saved choice isn't written through a theme.ini planted as a link,
    // nor does a folder where its lock file goes hang a save. The switch
    // still holds for this run.
    function test_a_planted_choice_file_is_left_alone() {
        var ini = ThemeTestHelper.installed("theme.ini")
        var lock = ThemeTestHelper.installed("theme.ini.lock")
        verify(ThemeTestHelper.writeFile(lock + "/x", "x"))
        verify(ThemeManager.select("test.partial"))
        compare(Theme.currentTheme, "test.partial")
        verify(ThemeManager.setDensity("touch"))
        ThemeTestHelper.clearInstalled()
        verify(ThemeManager.select("dark"))
        verify(ThemeManager.setDensity(""))

        var outsideFile = ThemeTestHelper.outside("choice.ini")
        verify(ThemeTestHelper.writeFile(outsideFile, "keep me"))
        // Skipped before the choice is touched: the tests after it read it.
        var probe = ThemeTestHelper.outside("link-probe")
        if (!ThemeTestHelper.makeLink(probe, outsideFile))
            skip("no file links here")
        verify(ThemeTestHelper.removeFile(probe))
        verify(ThemeTestHelper.removeFile(ini))
        verify(ThemeTestHelper.makeLink(ini, outsideFile))
        verify(ThemeManager.select("test.partial"))
        compare(Theme.currentTheme, "test.partial")
        verify(ThemeManager.setDensity("touch"))
        compare(ThemeTestHelper.readFile(outsideFile), "keep me")
        verify(ThemeTestHelper.removeFile(ini))
        verify(ThemeManager.select("dark"))
        verify(ThemeManager.setDensity(""))
        compare(ThemeTestHelper.savedTheme(), "dark")
    }

    // A theme.json planted as a link in a theme's folder isn't written
    // through: the folder is built anew and swapped in.
    function test_install_doesnt_write_through_a_planted_link() {
        var victim = ThemeTestHelper.outside("victim.txt")
        verify(ThemeTestHelper.writeFile(victim, "keep me"))
        if (!ThemeTestHelper.makeLink(ThemeTestHelper.installed("test.installed/theme.json"), victim))
            skip("no symlinks here")
        var r = ThemeManager.install(installPath("good.theme.json"))
        verify(r.ok, r.errors.join("; "))
        compare(ThemeTestHelper.readFile(victim), "keep me")
        verify(!ThemeTestHelper.isLink(ThemeTestHelper.installed("test.installed/theme.json")))
        verify(findTheme("test.installed"))
        compare(ThemeTestHelper.installedEntries(), ["test.installed"])
    }

    // A theme's folder planted as a link is neither replaced nor followed.
    function test_install_and_remove_refuse_a_linked_folder() {
        var elsewhere = ThemeTestHelper.outside("elsewhere")
        verify(ThemeTestHelper.writeFile(elsewhere + "/keep.txt", "keep me"))
        if (!ThemeTestHelper.makeLink(ThemeTestHelper.installed("test.installed"), elsewhere))
            skip("no symlinks here")
        verify(!ThemeManager.install(installPath("good.theme.json")).ok)
        compare(ThemeTestHelper.readFile(elsewhere + "/keep.txt"), "keep me")
        verify(!ThemeTestHelper.exists(elsewhere + "/theme.json"))
        compare(ThemeTestHelper.installedEntries(), ["test.installed"])
        // Not listed, so nothing to remove.
        verify(!findTheme("test.installed"))
        verify(!ThemeManager.remove("test.installed").ok)
        compare(ThemeTestHelper.readFile(elsewhere + "/keep.txt"), "keep me")
    }

    // A folder that isn't a valid theme is replaced without asking: the user
    // never saw it listed.
    function test_install_replaces_a_folder_that_isnt_a_theme() {
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed("test.installed/theme.json"), "{}"))
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed("test.installed/extra.txt"), "x"))
        ThemeTestHelper.startAgain()
        verify(!findTheme("test.installed"))
        compare(ThemeManager.check(installPath("good.theme.json")).replaces, "")
        var r = ThemeManager.install(installPath("good.theme.json"))
        verify(r.ok, r.errors.join("; "))
        verify(findTheme("test.installed"))
        verify(!ThemeTestHelper.exists(ThemeTestHelper.installed("test.installed/extra.txt")))
        compare(ThemeTestHelper.installedEntries(), ["test.installed"])
    }

    // Renamed aside, a theme is gone even where something in its folder
    // can't be deleted (a folder inside it is left alone).
    function test_remove_succeeds_once_the_theme_is_renamed() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        verify(ThemeManager.select("test.installed"))
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed("test.installed/sub/x.txt"), "x"))
        var r = ThemeManager.remove("test.installed")
        verify(r.ok, r.errors.join("; "))
        verify(!findTheme("test.installed"))
        compare(Theme.currentTheme, "dark")
        var left = ThemeTestHelper.installedEntries()
        compare(left.length, 1)
        verify(left[0].indexOf(".removing-") === 0, left[0])
    }

    // What remove() deletes after renaming it aside: a link, not what it
    // points to, so a folder swapped for one after the check loses nothing.
    function test_removing_a_link_keeps_its_target() {
        var elsewhere = ThemeTestHelper.outside("target")
        verify(ThemeTestHelper.writeFile(elsewhere + "/keep.txt", "keep me"))
        var link = ThemeTestHelper.installed("test.swapped")
        if (!ThemeTestHelper.makeLink(link, elsewhere))
            skip("no symlinks here")
        verify(ThemeTestHelper.removeThemeEntry(link))
        verify(!ThemeTestHelper.exists(link) && !ThemeTestHelper.isLink(link))
        compare(ThemeTestHelper.readFile(elsewhere + "/keep.txt"), "keep me")
        compare(ThemeTestHelper.installedEntries(), [])
    }

    // At most one byte past the limit; a folder or a missing file refused.
    function test_theme_files_are_read_to_the_limit() {
        var file = ThemeTestHelper.outside("plain.json")
        verify(ThemeTestHelper.writeFile(file, "0123456789abcdefXYZ"))
        compare(ThemeTestHelper.readThemeFile(file, false).data, "0123456789abcdefX")
        compare(ThemeTestHelper.readThemeFile(file, false).problem, "")
        compare(ThemeTestHelper.readThemeFile(ThemeTestHelper.outside("nope.json"), true).problem,
                "missing or unreadable")
        var folder = ThemeTestHelper.outside("folder.json")
        verify(ThemeTestHelper.writeFile(folder + "/inside.txt", "x"))
        compare(ThemeTestHelper.readThemeFile(folder, true).problem, "not a regular file")
        compare(ThemeManager.install(ThemeTestHelper.url(folder)).errors, ["Not a file: " + folder])
    }

    // A FIFO is refused at once, not waited on; an installed file may not be
    // a link.
    function test_theme_files_are_read_without_waiting() {
        var file = ThemeTestHelper.outside("plain.json")
        verify(ThemeTestHelper.writeFile(file, "0123456789abcdefXYZ"))
        var link = ThemeTestHelper.outside("link.json")
        if (ThemeTestHelper.makeLink(link, file)) {
            compare(ThemeTestHelper.readThemeFile(link, false).problem, "a link")
            compare(ThemeTestHelper.readThemeFile(link, true).data, "0123456789abcdefX")
        }
        var fifo = ThemeTestHelper.outside("pipe.theme.json")
        if (!ThemeTestHelper.makeFifo(fifo))
            skip("no FIFOs here")
        compare(ThemeTestHelper.readThemeFile(fifo, true).problem, "not a regular file")
        var i = ThemeManager.install(ThemeTestHelper.url(fifo))
        verify(!i.ok)
        compare(i.errors, ["Not a file: " + fifo])
    }

    // What an install or a remove that stopped half way left is deleted at
    // the next start; nothing else is.
    function test_leftovers_are_deleted_at_start() {
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed(".installing-1/theme.json"), "{}"))
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed(".removing-2/theme.json"), "{}"))
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed(".keep/theme.json"), "{}"))
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        ThemeTestHelper.startAgain()
        compare(ThemeTestHelper.installedEntries(), [".keep", "test.installed"])
        verify(findTheme("test.installed"))
    }

    // A leftover that is a link, or holds one, loses the link only.
    function test_leftover_links_are_not_followed() {
        var target = ThemeTestHelper.outside("left")
        verify(ThemeTestHelper.writeFile(target + "/keep.txt", "keep me"))
        if (!ThemeTestHelper.makeLink(ThemeTestHelper.installed(".removing-9"), target))
            skip("no links here")
        verify(ThemeTestHelper.makeLink(ThemeTestHelper.installed(".removing-8/inner"), target))
        ThemeTestHelper.startAgain()
        compare(ThemeTestHelper.installedEntries(), [])
        compare(ThemeTestHelper.readFile(target + "/keep.txt"), "keep me")
    }

    // A replace that stopped between its two renames: the old theme set
    // aside is put back, its new version deleted.
    function test_an_interrupted_replace_keeps_the_old_theme() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        var folder = ThemeTestHelper.installed("test.installed")
        var old = ThemeTestHelper.readFile(folder + "/theme.json")
        verify(ThemeTestHelper.removeThemeEntry(folder))
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.replacedName("test.installed") + "/theme.json", old))
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed(".installing-2e/theme.json"),
            ThemeTestHelper.readFile(ThemeTestHelper.urlPath(installPath("good-v2.theme.json")))))
        ThemeTestHelper.startAgain()
        compare(ThemeTestHelper.installedEntries(), ["test.installed"])
        compare(ThemeTestHelper.readFile(folder + "/theme.json"), old)
        compare(findTheme("test.installed").name, "Installed")
    }

    // One that can't be put back now isn't deleted: the next start tries again.
    function test_an_old_theme_that_cant_be_put_back_is_kept() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        var folder = ThemeTestHelper.installed("test.installed")
        var old = ThemeTestHelper.readFile(folder + "/theme.json")
        verify(ThemeTestHelper.removeThemeEntry(folder))
        var aside = ThemeTestHelper.replacedName("test.installed")
        verify(ThemeTestHelper.writeFile(aside + "/theme.json", old))
        // Renaming in a read-only folder fails; deleting inside the theme's doesn't.
        var dir = ThemeTestHelper.installed("")
        verify(ThemeTestHelper.setWritable(dir, false))
        try {
            ThemeTestHelper.startAgain()
        } finally {
            verify(ThemeTestHelper.setWritable(dir, true))
        }
        verify(ThemeTestHelper.readFile(aside + "/theme.json") === old
               || ThemeTestHelper.readFile(folder + "/theme.json") === old)
        ThemeTestHelper.startAgain()
        compare(ThemeTestHelper.installedEntries(), ["test.installed"])
        compare(ThemeTestHelper.readFile(folder + "/theme.json"), old)
    }

    // Once the new version is in, the old one set aside is a leftover.
    function test_a_finished_replace_drops_the_old_theme() {
        verify(ThemeManager.install(installPath("good-v2.theme.json")).ok)
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed(".replacing-1f-test.installed/theme.json"), "{}"))
        ThemeTestHelper.startAgain()
        compare(ThemeTestHelper.installedEntries(), ["test.installed"])
        compare(findTheme("test.installed").name, "Installed v2")
    }

    // One with no id, a hidden id, or that is a link isn't put back.
    function test_odd_replace_leftovers_are_deleted() {
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed(".replacing-1f/theme.json"), "{}"))
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed(".replacing-2e-.hidden/theme.json"), "{}"))
        var target = ThemeTestHelper.outside("aside")
        verify(ThemeTestHelper.writeFile(target + "/theme.json", "keep me"))
        // Where links can be made.
        ThemeTestHelper.makeLink(ThemeTestHelper.installed(".replacing-3d-test.linked"), target)
        ThemeTestHelper.startAgain()
        compare(ThemeTestHelper.installedEntries(), [])
        compare(ThemeTestHelper.readFile(target + "/theme.json"), "keep me")
    }

    // ----- gradients -----

    function gradientDoc(gradients, palette) {
        return minimalDoc({ gradients: gradients, palette: palette || {} })
    }
    function hasWarning(r, text) {
        return r.warnings.join("\n").indexOf(text) >= 0
    }

    function test_gradient_slots() {
        compare(ThemeRegistry.gradientSlots, ["background", "primary"])
    }

    function test_linear_gradient_is_read_sorted_with_defaults() {
        var r = ThemeTestHelper.parse(gradientDoc({
            background: { type: "linear", stops: [[1, "#000000"], ["0.5", "#808080"], [0, "#FFFFFF"]] },
            primary: { type: "linear", angle: -270, stops: [[0, "#FF000080"], [1, "#00FF00"]] }
        }))
        verify(r.ok, r.errors.join("; "))
        var bg = r.theme.gradients.background
        compare(bg.type, "linear")
        compare(bg.angle, 90)                   // top to bottom unless set
        compare(bg.stops.length, 3)
        compare(bg.stops[0].position, 0)
        compare(bg.stops[0].color.toString(), "#ffffff")
        compare(bg.stops[1].position, 0.5)      // a numeric string, as some editors write
        compare(bg.stops[2].color.toString(), "#000000")
        compare(r.theme.gradients.primary.angle, 90)
        fuzzyCompare(r.theme.gradients.primary.stops[0].color.a, 128 / 255, 0.001)   // CSS order
    }

    function test_radial_gradient_defaults() {
        var r = ThemeTestHelper.parse(gradientDoc({
            background: { type: "radial", stops: [[0, "#FFFFFF"], [1, "#000000"]] }
        }))
        verify(r.ok)
        var g = r.theme.gradients.background
        compare(g.type, "radial")
        compare(g.center, [0.5, 0.5])
        compare(g.radius, 1)
        compare(g.angle, undefined)
    }

    function test_gradient_numbers_out_of_range_are_clamped() {
        var r = ThemeTestHelper.parse(gradientDoc({
            background: { type: "radial", center: [2, -1], radius: 9,
                          stops: [[-0.5, "#202020"], [1.5, "#000000"]] }
        }), true)
        verify(r.ok, r.errors.join("; "))
        var g = r.theme.gradients.background
        compare(g.center, [1, 0])
        compare(g.radius, 3)
        compare(g.stops[0].position, 0)
        compare(g.stops[1].position, 1)
        verify(hasWarning(r, "gradients.background.radius"), r.warnings.join("; "))
        verify(hasWarning(r, "gradients.background.stops"), r.warnings.join("; "))
    }

    function test_undrawable_gradients_are_dropped_or_refused() {
        var stops = [[0, "#FFFFFF"], [1, "#000000"]]
        var nine = []
        for (var i = 0; i < 9; ++i)
            nine.push([i / 8, "#FFFFFF"])
        var cases = [
            "nope",
            { type: "conic", stops: stops },
            { stops: stops },
            { type: "linear", stops: [[0, "#FFFFFF"]] },
            { type: "linear", stops: nine },
            { type: "linear", stops: [[0, "#FFFFFF", 1], [1, "#000000"]] },
            { type: "linear", stops: [[0, "white"], [1, "#000000"]] },
            { type: "linear", stops: [["start", "#FFFFFF"], [1, "#000000"]] },
            { type: "linear", angle: "steep", stops: stops },
            { type: "radial", center: [0.5], stops: stops },
            { type: "radial", radius: "big", stops: stops },
        ]
        for (var j = 0; j < cases.length; ++j) {
            var doc = gradientDoc({ primary: cases[j] })
            var lenient = ThemeTestHelper.parse(doc)
            verify(lenient.ok, "case " + j + ": " + lenient.errors.join("; "))
            compare(lenient.theme.gradients.primary, undefined, "case " + j)
            verify(hasWarning(lenient, "gradients.primary"), "case " + j)
            var strict = ThemeTestHelper.parse(doc, true)
            verify(!strict.ok, "case " + j + " must not install")
            verify(strict.errors.join(" ").indexOf("gradients.primary") >= 0, "case " + j)
        }
    }

    // A newer theme's slots still install; their gradients just aren't drawn.
    function test_unknown_slot_is_a_warning() {
        var doc = gradientDoc({ sidebar: { type: "linear", stops: [[0, "#FFFFFF"], [1, "#000000"]] } })
        var strict = ThemeTestHelper.parse(doc, true)
        verify(strict.ok, strict.errors.join("; "))
        verify(hasWarning(strict, "gradients.sidebar"))
        compare(Object.keys(strict.theme.gradients).length, 0)
    }

    function test_gradients_must_be_an_object() {
        var doc = minimalDoc({ gradients: [1, 2] })
        verify(!ThemeTestHelper.parse(doc, true).ok)
        var lenient = ThemeTestHelper.parse(doc)
        verify(lenient.ok)
        verify(hasWarning(lenient, "'gradients' is not an object"))
    }

    function test_gradients_is_a_known_key() {
        var r = ThemeTestHelper.parse(gradientDoc({}))
        compare(r.warnings.length, 0, r.warnings.join("; "))
    }

    // The label sits on every part of a primary gradient, not on `primary`.
    function test_primary_foreground_reads_on_every_stop() {
        function fg(gradient, palette) {
            return ThemeTestHelper.parse(gradientDoc({ primary: gradient }, palette)).theme.palette.primaryForeground
        }
        var light = { type: "linear", stops: [[0, "#FFFFFF"], [1, "#808080"]] }
        var dark = { type: "linear", stops: [[0, "#C8460F"], [1, "#202020"]] }
        compare(fg(light, { primary: "#C0C0C0" }).toString(), "#000000")
        compare(fg(dark, { primary: "#802010" }).toString(), "#ffffff")
        compare(fg(light, { primaryForeground: "#11111B" }).toString(), "#11111b")
    }

    // A checkbox still fills with the palette's primary: the label colour is
    // chosen for it too, and a pair that can't work warns.
    function test_primary_foreground_also_reads_on_palette_primary() {
        var light = { type: "linear", stops: [[0, "#FFD6A5"], [1, "#FFC6FF"]] }
        var r = ThemeTestHelper.parse(gradientDoc({ primary: light }, { primary: "#3A0CA3" }))
        verify(r.ok)
        verify(hasWarning(r, "'palette.primaryForeground' is hard to read on 'palette.primary'"),
               r.warnings.join("; "))
        // Without a gradient the label isn't checked on it again.
        var flat = ThemeTestHelper.parse(gradientDoc({}, { primary: "#3A0CA3" }))
        verify(!hasWarning(flat, "primaryForeground"), flat.warnings.join("; "))
        compare(flat.theme.palette.primaryForeground.toString(), "#ffffff")
    }

    // A stop with alpha is read as it shows, over the page.
    function test_translucent_stops_count_over_the_page() {
        var clear = { type: "linear", stops: [[0, "#FFFFFF00"], [1, "#FFFFFF00"]] }
        var r = ThemeTestHelper.parse(gradientDoc({ background: clear }, { background: "#000000" }))
        verify(!hasWarning(r, "hard to read"), r.warnings.join("; "))
        var lit = ThemeTestHelper.parse(gradientDoc({ background: clear }, { background: "#FFFFFF" }))
        verify(hasWarning(lit, "'palette.text' is hard to read on 'gradients.background' at #FFFFFF00 ("),
               lit.warnings.join("; "))
    }

    function test_low_contrast_on_a_gradient_warns() {
        // Dark's white text on a stop that is nearly white.
        var r = ThemeTestHelper.parse(gradientDoc({
            background: { type: "linear", stops: [[0, "#101010"], [1, "#F0F0F0"]] }
        }))
        verify(r.ok)
        verify(hasWarning(r, "'palette.text' is hard to read on 'gradients.background' at #F0F0F0"),
               r.warnings.join("; "))
        verify(!hasWarning(r, "#101010"))
        var own = ThemeTestHelper.parse(gradientDoc({
            primary: { type: "linear", stops: [[0, "#FFFF00"], [1, "#202020"]] }
        }, { primaryForeground: "#FFFFFF" }))
        verify(hasWarning(own, "'palette.primaryForeground' is hard to read on 'gradients.primary' at #FFFF00"),
               own.warnings.join("; "))
        // Installing, it fails.
        var strict = ThemeTestHelper.parse(gradientDoc({
            background: { type: "linear", stops: [[0, "#101010"], [1, "#F0F0F0"]] }
        }), true)
        verify(!strict.ok)
        verify(hasError(strict, "'palette.text' is hard to read on 'gradients.background' at #F0F0F0"),
               strict.errors.join("; "))
    }

    // A primary button's label that can't be seen when pressed fails an
    // install, even where at rest it's only hard to read.
    function test_pressed_contrast_fails_install() {
        var grey = { type: "linear", stops: [[0, "#484848"], [1, "#484848"]] }
        var r = ThemeTestHelper.parse(gradientDoc({ primary: grey }, { primaryForeground: "#000000" }), true)
        verify(!r.ok)
        verify(hasError(r, "'palette.primaryForeground' is hard to read on 'gradients.primary' when pressed, at #484848 (1.8:1)"),
               r.errors.join("; "))
        verify(hasWarning(r, "'palette.primaryForeground' is hard to read on 'gradients.primary' at #484848 (2.2:1)"),
               r.warnings.join("; "))
        verify(!hasError(r, "hovered") && !hasWarning(r, "hovered"), r.errors.concat(r.warnings).join("; "))
    }

    // A hovered or pressed button tints its gradient: the label must read on
    // that too. Black reads on #666666 (3.7:1), not 20% darker (2.6:1).
    function test_contrast_is_checked_when_pressed() {
        var grey = { type: "linear", stops: [[0, "#666666"], [1, "#666666"]] }
        var r = ThemeTestHelper.parse(gradientDoc({ primary: grey },
                                                  { primary: "#666666", primaryForeground: "#000000" }))
        verify(hasWarning(r, "'palette.primaryForeground' is hard to read on 'gradients.primary' when pressed, at #666666 (2.6:1)"),
               r.warnings.join("; "))
        verify(!hasWarning(r, "hovered"), r.warnings.join("; "))
        compare(r.warnings.filter(w => w.indexOf("hard to read") >= 0).length, 1, r.warnings.join("; "))
    }

    // White reads on #909090 (3.2:1), not with 8% more white (2.8:1).
    function test_contrast_is_checked_when_hovered() {
        var grey = { type: "linear", stops: [[0, "#909090"], [1, "#909090"]] }
        var r = ThemeTestHelper.parse(gradientDoc({ primary: grey },
                                                  { primary: "#909090", primaryForeground: "#FFFFFF" }))
        verify(hasWarning(r, "'palette.primaryForeground' is hard to read on 'gradients.primary' when hovered, at #"),
               r.warnings.join("; "))
        verify(!hasWarning(r, "pressed"), r.warnings.join("; "))
        // Only the page's gradient: nothing is laid over it.
        var page = ThemeTestHelper.parse(gradientDoc({ background: grey }, { text: "#FFFFFF" }))
        verify(!hasWarning(page, "'palette.text' is hard to read"), page.warnings.join("; "))
    }

    // Unset, the label is picked to read in every state if one can: black
    // reads best at rest here (4.0:1 to 3.9:1) but not pressed (2.9:1).
    function test_label_is_picked_to_read_when_pressed() {
        var greys = { type: "linear", stops: [[0, "#6C6C6C"], [1, "#818181"]] }
        var r = ThemeTestHelper.parse(gradientDoc({ primary: greys }, { primary: "#6C6C6C" }))
        compare(r.theme.palette.primaryForeground.toString(), "#ffffff")
        verify(!hasWarning(r, "hard to read"), r.warnings.join("; "))
    }

    // A warning names a stop as the theme writes it, not as drawn.
    function test_warning_names_the_stop_as_written() {
        var red = { type: "linear", stops: [[0, "#FF000080"], [1, "#FF000080"]] }
        var r = ThemeTestHelper.parse(gradientDoc({ primary: red },
                                                  { primary: "#0000FF", primaryForeground: "#7F007F" }))
        verify(hasWarning(r, "'palette.primaryForeground' is hard to read on 'gradients.primary' at #FF000080 ("),
               r.warnings.join("; "))
    }

    // Between two stops that each read, text can vanish.
    function test_contrast_is_checked_between_stops() {
        var r = ThemeTestHelper.parse(gradientDoc({
            background: { type: "linear", angle: 0, stops: [[0, "#000000"], [1, "#FFFFFF"]] }
        }, { text: "#777777" }))
        verify(hasWarning(r, "'palette.text' is hard to read on 'gradients.background' at #"),
               r.warnings.join("; "))
        verify(!hasWarning(r, "at #000000") && !hasWarning(r, "at #FFFFFF"), r.warnings.join("; "))
    }

    // Text with alpha reads as it shows, over the gradient.
    function test_translucent_text_counts_over_the_gradient() {
        var dark = { type: "linear", stops: [[0, "#000000"], [1, "#101010"]] }
        var solid = ThemeTestHelper.parse(gradientDoc({ background: dark }, { text: "#FFFFFF" }))
        verify(!hasWarning(solid, "hard to read"), solid.warnings.join("; "))
        var faint = ThemeTestHelper.parse(gradientDoc({ background: dark }, { text: "#FFFFFF20" }))
        verify(hasWarning(faint, "'palette.text' is hard to read on 'gradients.background'"),
               faint.warnings.join("; "))
    }

    // A translucent primary gradient shows the palette's primary beneath it,
    // as LogosSurface draws it, not the page.
    function test_translucent_primary_counts_over_palette_primary() {
        var clear = { type: "linear", stops: [[0, "#FFFFFF00"], [1, "#FFFFFF00"]] }
        var r = ThemeTestHelper.parse(gradientDoc({ primary: clear }, { primary: "#FFFFFF" }))
        compare(r.theme.palette.primaryForeground.toString(), "#000000")
        verify(!hasWarning(r, "hard to read"), r.warnings.join("; "))
    }

    // Theme.gradients and brush() hand out the stops as drawn: a translucent
    // one already laid over the slot's palette colour.
    function test_gradients_are_given_as_drawn() {
        verify(ThemeManager.select("test.translucent"))
        compare(Theme.gradients.primary.stops[0].color.toString(), "#80007f")
        compare(Theme.gradients.background.stops[0].color.toString(), "#000000")
        compare(ThemeTestHelper.storeBrush("primary", 0, 0, 10, 10).first.toString(), "#80007f")
        compare(ThemeRegistry.gradientsOf("test.translucent").primary.stops[1].color.toString(), "#0040bf")
        ThemeManager.select("dark")
    }

    SignalSpy { id: gradientsSpy; target: ThemeRegistry; signalName: "gradientsChanged" }

    // What a host repainting on paletteChanged gets from the store.
    property var brushOnPaletteChange: null
    Connections {
        target: ThemeRegistry
        function onPaletteChanged() {
            tc.brushOnPaletteChange = ThemeTestHelper.storeBrush("background", 0, 0, 10, 10)
        }
    }

    // A switch sets the palette and gradients before saying either changed.
    function test_palette_signal_sees_the_new_gradients() {
        verify(ThemeManager.select("test.gradient"))
        compare(brushOnPaletteChange.type, "linear")
        verify(ThemeManager.select("dark"))
        compare(brushOnPaletteChange.solid.toString(), "#ff0000")
        brushOnPaletteChange = null
    }

    function test_gradients_follow_the_current_theme() {
        ThemeManager.select("dark")
        compare(Object.keys(Theme.gradients).length, 0)
        gradientsSpy.clear()
        verify(ThemeManager.select("test.gradient"))
        compare(gradientsSpy.count, 1)
        compare(Theme.gradients.background.type, "linear")
        compare(Theme.gradients.primary.stops[0].color.toString(), "#ffb36b")
        // A theme without gradients has none: they never come from another theme.
        verify(ThemeManager.select("test.partial"))
        compare(Object.keys(Theme.gradients).length, 0)
        compare(Object.keys(ThemeRegistry.gradientsOf("test.gradient")).length, 2)
        compare(Object.keys(ThemeRegistry.gradientsOf("dark")).length, 0)
        ThemeManager.select("dark")
    }

    // A host painting in C++ gets the same gradient, laid over the area it gives.
    function test_cpp_brush_follows_the_gradient() {
        verify(ThemeManager.select("test.gradient"))
        var bg = ThemeTestHelper.storeBrush("background", 10, 20, 100, 200)
        compare(bg.type, "linear")
        compare(bg.start, Qt.point(60, 20))        // 90°: top to bottom
        compare(bg.end, Qt.point(60, 220))
        compare(bg.first.toString(), "#201848")
        var primary = ThemeTestHelper.storeBrush("primary", 0, 0, 100, 50)
        compare(primary.start, Qt.point(0, 25))    // 0°: left to right
        compare(primary.end, Qt.point(100, 25))
        compare(primary.stops, 2)
        ThemeManager.select("dark")
        compare(ThemeTestHelper.storeBrush("background", 0, 0, 100, 100).solid.toString(), "#ff0000")
    }

    // ----- what apps' QML can reach -----

    // Apps' views import Logos.Theme too: they can read the theme, not change it.
    function test_qml_can_read_but_not_switch() {
        var threw = false
        try {
            ThemeRegistry.current = "test.partial"
        } catch (e) {
            threw = true
        }
        verify(threw, "ThemeRegistry.current must be read-only")
        compare(Theme.currentTheme, "dark")
        compare(typeof Theme.setTheme, "undefined")
        compare(typeof Theme.switchTheme, "undefined")
        compare(typeof ThemeRegistry.install, "undefined")
        compare(typeof ThemeRegistry.parse, "undefined")
    }
}
