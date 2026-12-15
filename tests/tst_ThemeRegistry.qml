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
        var themes = ["dark", "test.partial", "test.light"]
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
                          stops: [[-0.5, "#FFFFFF"], [1.5, "#000000"]] }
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
        // Without a gradient nothing new is checked.
        var flat = ThemeTestHelper.parse(gradientDoc({}, { primary: "#3A0CA3" }))
        compare(flat.warnings.length, 0, flat.warnings.join("; "))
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
    }

    // A hovered or pressed button tints its gradient: the label must read on
    // that too. Black reads on #666666 (3.7:1), not 20% darker (2.7:1).
    function test_contrast_is_checked_when_pressed() {
        var grey = { type: "linear", stops: [[0, "#666666"], [1, "#666666"]] }
        var r = ThemeTestHelper.parse(gradientDoc({ primary: grey },
                                                  { primary: "#666666", primaryForeground: "#000000" }))
        verify(hasWarning(r, "'palette.primaryForeground' is hard to read on 'gradients.primary' when pressed, at #666666 (2.7:1)"),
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
        verify(!hasWarning(page, "hard to read"), page.warnings.join("; "))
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
