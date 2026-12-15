import QtQuick
import QtTest

import Logos.Theme
import LogosTests

// main.cpp gives the store tests/fixtures/themes, and registers ThemeManager
// (the host's object, installing into a throwaway directory) and
// ThemeTestHelper.
TestCase {
    name: "ThemeRegistry"

    function initTestCase() {
        ThemeTestHelper.clearInstalled()
    }

    function cleanupTestCase() {
        ThemeManager.select("dark")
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
        compare(names[0], "dark")
        for (var i = 0; i < builtinIds.length; ++i)
            verify(names.indexOf(builtinIds[i]) > 0
                   && names.indexOf(builtinIds[i]) < names.indexOf("test.partial"), builtinIds[i])
    }

    // Loading is lenient: a typo in a shipped file would drop that colour
    // silently (or all of Light). Strictly, with nothing to warn about.
    function test_builtin_files_are_clean() {
        for (var i = 0; i < builtinIds.length; ++i) {
            var doc = ThemeTestHelper.builtinDocument(builtinIds[i])
            verify(doc.length > 0, builtinIds[i] + " is not in the library")
            var r = ThemeTestHelper.parse(doc, true)
            verify(r.ok, builtinIds[i] + ": " + r.errors.join("; "))
            compare(r.warnings.length, 0, builtinIds[i] + ": " + r.warnings.join("; "))
            compare(r.theme.id, builtinIds[i])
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
        verify(ThemeManager.install(installPath("good-v2.theme.json")).ok)
        compare(paletteSpy.count, 1)
        compare(ThemeTestHelper.storeColor("background").toString(), "#406080")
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
        compare(Theme.palette.background.toString(), "#204060")
        ThemeManager.select("dark")
    }

    function test_reinstall_replaces_the_theme() {
        verify(ThemeManager.install(installPath("good.theme.json")).ok)
        ThemeManager.select("test.installed")
        verify(ThemeManager.install(installPath("good-v2.theme.json")).ok)
        compare(Theme.palette.background.toString(), "#406080")
        compare(Theme.themeInfo["test.installed"].name, "Installed v2")
        ThemeManager.select("dark")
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
        verify(!ThemeManager.install(installPath("nope.json")).ok)
        verify(!ThemeManager.install("https://example.com/theme.json").ok)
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
