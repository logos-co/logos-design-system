import QtQuick
import QtTest

import Logos.Icons
import Logos.Theme
import LogosTests

// A theme's icon pack (docs/themes.md, "Icons"): each SVG read by the design
// system itself, kept as plain shapes in the colour of the icon it replaces,
// and shown by name in every view.
TestCase {
    id: testCase
    name: "ThemeIcons"
    width: 100
    height: 100

    // Lucide's check (ISC), as shared.
    readonly property string tick: '<!-- @license lucide-static v0.460.0 - ISC -->\n'
        + '<svg class="lucide lucide-check" xmlns="http://www.w3.org/2000/svg" width="24" height="24" '
        + 'viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" '
        + 'stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5" /></svg>'
    // Lucide's triangle-alert (ISC): arcs with their flags run together.
    readonly property string alert: '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" '
        + 'stroke="currentColor" stroke-width="2"><path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3"/>'
        + '<path d="M12 9v4"/><path d="M12 17h.01"/></svg>'

    function init() {
        ThemeManager.select("dark")
        ThemeTestHelper.clearInstalled()
    }
    function cleanupTestCase() {
        ThemeManager.select("dark")
        ThemeTestHelper.clearInstalled()
    }

    function svg(body, attrs) {
        return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"' + (attrs || "") + '>' + body + '</svg>'
    }
    function square(attrs) {
        return svg('<rect x="4" y="4" width="16" height="16"' + (attrs || "") + '/>')
    }
    function kept(text, name) {
        const r = ThemeTestHelper.iconSanitized(text, name || "check")
        verify(r.ok, r.problem)
        return r
    }
    function refused(text, why) {
        const r = ThemeTestHelper.iconSanitized(text, "check")
        verify(!r.ok, "kept: " + r.svg)
        if (why)
            verify(r.problem.indexOf(why) >= 0, r.problem)
        return r
    }
    function doc(icons, id) {
        return { formatVersion: 1, id: id || "test.icons", name: "Icons", author: "tests", mode: "dark", icons: icons }
    }
    function parsed(icons, strict) {
        return ThemeTestHelper.parse(JSON.stringify(doc(icons)), strict)
    }
    function shared(icons, file) {
        const path = ThemeTestHelper.outside(file || "icons.theme.json")
        verify(ThemeTestHelper.writeFile(path, JSON.stringify(doc(icons))))
        return ThemeTestHelper.url(path)
    }
    function contains(list, text) {
        for (let i = 0; i < list.length; ++i)
            if (list[i].indexOf(text) >= 0)
                return true
        return false
    }
    function packUrl(url) {
        return /^image:\/\/logos-icons\/[0-9a-f]{32}$/.test(String(url))
    }

    // ===== Which icons =====

    // Every LogosIcons icon is replaceable but the brand marks and the
    // artwork, and its replacement paints as the icon it replaces does.
    function test_names_are_LogosIcons() {
        const shown = []
        for (const key in LogosIcons) {
            if (/^qrc:/.test(String(LogosIcons[key])) && key !== "onboardingBackdrop")
                shown.push(key)
        }
        const expected = ThemeTestHelper.iconNames().concat(ThemeTestHelper.fixedIconNames())
        compare(shown.slice().sort(), expected.slice().sort())
        // `unthemed` has each one a pack may replace, as it is without one.
        const unthemed = []
        for (const key in LogosIcons.unthemed) {
            if (/^qrc:/.test(String(LogosIcons.unthemed[key])))
                unthemed.push(key)
        }
        compare(unthemed.slice().sort(), ThemeTestHelper.iconNames().slice().sort())
        for (const name of ThemeTestHelper.iconNames())
            compare(String(LogosIcons.unthemed[name]), String(LogosIcons[name]), name)
        for (const name of ThemeTestHelper.iconNames()) {
            const paints = ThemeTestHelper.iconFilePaints(LogosIcons[name])
            compare(paints.length, 1, name + ": " + paints)
            compare(paints[0], String(ThemeTestHelper.iconColour(name)), name)
            const size = ThemeTestHelper.iconSize(name)
            const file = ThemeTestHelper.iconFileSize(LogosIcons[name])
            compare(size.width, file.width, name)
            compare(size.height, file.height, name)
        }
    }

    // As large as the icon it replaces, in its own proportions.
    function test_sized_as_the_icon_it_replaces() {
        verify(kept(tick, "workspace").svg.indexOf('width="50" height="50"') >= 0)
        verify(kept(tick, "close").svg.indexOf('width="37" height="37"') >= 0)
        verify(kept(tick, "triangleUp").svg.indexOf('width="10" height="10"') >= 0)
        verify(kept(svg("").replace('viewBox="0 0 24 24"', 'viewBox="0 0 40 10"'), "triangleUp")
               .svg.indexOf('width="20" height="5"') >= 0)
        verify(!ThemeTestHelper.iconSanitized(tick, "github").ok)
    }

    function test_brand_marks_are_not_replaced() {
        const r = parsed({ github: tick, logosStorage: tick, check: tick }, true)
        verify(r.ok, r.errors)
        verify(contains(r.warnings, "'icons.github' can't be replaced"), r.warnings)
        verify(contains(r.warnings, "'icons.logosStorage' can't be replaced"), r.warnings)
        compare(Object.keys(r.theme.icons), ["check"])
    }

    // For an icon whose meaning a theme mustn't change, such as a trust
    // verdict: the design system's own, under any pack.
    function test_unthemed_ignores_the_pack() {
        verify(ThemeManager.install(shared({ check: tick, install: tick })).ok)
        verify(ThemeManager.select("test.icons"))
        verify(packUrl(LogosIcons.check))
        verify(packUrl(LogosIcons.install))
        verify(/^qrc:.*check\.svg$/.test(String(LogosIcons.unthemed.check)), LogosIcons.unthemed.check)
        verify(/^qrc:.*install\.svg$/.test(String(LogosIcons.unthemed.install)), LogosIcons.unthemed.install)
    }

    // Shared within 64 KiB, but larger with its icons written again.
    function test_theme_larger_once_icons_written_again() {
        const icon = svg('<path d="M2 2h20v20h-20z' + "h1v1h-1v-1".repeat(500) + '"/>')
        const icons = {}
        for (const name of ["back", "refresh", "install", "trash", "more", "search", "grid", "list", "copy"])
            icons[name] = icon
        verify(JSON.stringify(doc(icons)).length < 64 * 1024)
        compare(ThemeManager.check(shared(icons)).errors,
                ["The theme is larger than 64 KiB once its icons are written again."])
    }

    function test_unknown_names_and_values() {
        let r = parsed({ bogus: tick, "<b>x</b>": tick }, true)
        verify(r.ok, r.errors)
        verify(contains(r.warnings, "unknown icon 'icons.bogus' ignored"), r.warnings)
        verify(contains(r.warnings, "unknown icon 'icons.?b?x??b?' ignored"), r.warnings)
        r = parsed({ check: 42 }, true)
        verify(!r.ok)
        verify(contains(r.errors, "'icons.check' must be an SVG as a string"), r.errors)
        r = parsed({ check: 42 }, false)
        verify(r.ok)
        verify(contains(r.warnings, "'icons.check' must be an SVG as a string; ignored"), r.warnings)
        r = parsed([tick], true)
        verify(contains(r.errors, "'icons' is not an object"), r.errors)
    }

    // ===== What is kept =====

    function test_kept_as_plain_shapes_in_its_colour() {
        const r = kept(tick)
        compare(r.svg, '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" '
                + 'fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">'
                + '<path d="M 20 6 L 9 17 l -5 -5"/></svg>')
        compare(r.ignored, [])
        verify(r.draws)
        // In the colour of the icon it replaces, however it was painted.
        verify(kept(tick, "warning").svg.indexOf('stroke="#ffffff"') >= 0)
        verify(kept(tick, "info").svg.indexOf('stroke="#ffffff"') >= 0)
        verify(kept(tick, "back").svg.indexOf('stroke="#5c5c5c"') >= 0)
        verify(kept(svg('<path d="M0 0h24v24z" fill="red"/>'), "list").svg.indexOf('fill="#727272"') >= 0)
    }

    // SVG fills black where nothing says: an icon fills in its colour.
    function test_unpainted_shapes_fill_in_its_colour() {
        compare(kept(square()).svg, '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" '
                + 'viewBox="0 0 24 24" fill="#ffffff"><rect x="4" y="4" width="16" height="16"/></svg>')
        verify(kept(svg('<rect width="1" height="1"/>', ' fill="inherit"')).svg.indexOf('fill="#ffffff"') >= 0)
    }

    function test_paths_written_again_data() {
        return [
            { tag: "implicit lineto", d: "M1,2,3,4", out: "M 1 2 L 3 4" },
            { tag: "relative moveto", d: "m1 2 3 4", out: "m 1 2 l 3 4" },
            { tag: "flags run together", d: "M0 0a2 2 0 012-2", out: "M 0 0 a 2 2 0 0 1 2 -2" },
            { tag: "numbers run together", d: "M.5.5L-1-2e1", out: "M 0.5 0.5 L -1 -20" },
            { tag: "close then move", d: "M1 2zM3 4", out: "M 1 2 z M 3 4" },
            { tag: "every command", d: "M0 0L1 1H2V3C1 2 3 4 5 6S1 2 3 4Q1 2 3 4T5 6A1 1 0 1 0 2 2Z",
              out: "M 0 0 L 1 1 H 2 V 3 C 1 2 3 4 5 6 S 1 2 3 4 Q 1 2 3 4 T 5 6 A 1 1 0 1 0 2 2 Z" },
            // As SVG draws it: a line.
            { tag: "arc without a radius", d: "M0 0a0 2 0 0 1 2 -2A2 0 0 1 1 4 4", out: "M 0 0 l 2 -2 L 4 4" },
        ]
    }
    function test_paths_written_again(data) {
        const r = kept(svg('<path d="' + data.d + '"/>'))
        verify(r.svg.indexOf('d="' + data.out + '"') >= 0, r.svg)
    }

    function test_paths_refused_data() {
        return [
            { tag: "no moveto first", d: "L1 2" },
            { tag: "missing number", d: "M1" },
            { tag: "numbers after close", d: "M1 2z 3 4" },
            { tag: "flag not 0 or 1", d: "M0 0a1 1 0 2 0 3 3" },
            { tag: "overflow", d: "M1e999 0" },
            { tag: "too far", d: "M200000 0" },
            { tag: "unknown command", d: "M1 2X3 4" },
            { tag: "not a number", d: "M1 2Lnan 4" },
        ]
    }
    function test_paths_refused(data) {
        refused(svg('<path d="' + data.d + '"/>'), "<path> has a 'd' it can't read")
    }

    function test_real_icons_kept() {
        const r = kept(alert, "warning")
        verify(r.draws)
        verify(r.svg.indexOf('d="m 21.73 18 l -8 -14 a 2 2 0 0 0 -3.48 0 l -8 14 A 2 2 0 0 0 4 21 h 16 a 2 2 0 0 0 1.73 -3"') >= 0, r.svg)
        verify(r.svg.indexOf('d="M 12 17 h 0.01"') >= 0, r.svg)
    }

    function test_shapes_kept() {
        const r = kept(svg('<g><circle cx="12" cy="12" r="4"/><ellipse cx="1" cy="1" rx="2" ry="3"/>'
                           + '<line x1="0" y1="0" x2="24px" y2="24" stroke="#000"/><polyline points="1,2 3,4"/>'
                           + '<polygon points="1 2 3 4 5 6"/><rect width="2" height="2" rx="1"/></g>'))
        for (const part of ['<circle cx="12" cy="12" r="4"/>', '<ellipse cx="1" cy="1" rx="2" ry="3"/>',
                            '<line x1="0" y1="0" x2="24" y2="24" stroke="#ffffff"/>', '<polyline points="1 2 3 4"/>',
                            '<polygon points="1 2 3 4 5 6"/>', '<rect width="2" height="2" rx="1"/>'])
            verify(r.svg.indexOf(part) >= 0, part + " in " + r.svg)
        refused(svg('<polygon points="1 2 3"/>'), "has 'points' it can't read")
        // No points, like no 'd': nothing to draw.
        compare(kept(svg('<polyline points=""/><polygon points=" "/><polygon/><rect width="1" height="1"/>')).svg,
                kept(svg('<rect width="1" height="1"/>')).svg)
        refused(svg('<circle r="-1"/>'), "has a 'r' that isn't a number")
        refused(svg('<rect width="10%" height="2"/>'), "has a 'width' that isn't a number")
    }

    function test_paints() {
        verify(kept(square(' fill="none" stroke="rgb(1, 2, 3)"')).svg.indexOf('fill="none" stroke="#ffffff"') >= 0)
        verify(kept(square(' fill="transparent"')).svg.indexOf('<rect x="4" y="4" width="16" height="16" fill="none"/>') >= 0)
        refused(square(' fill="url(#g)"'), "paints with a gradient or pattern")
        refused(square(' stroke="var(--x)"'), "has a 'stroke' that isn't a colour")
        refused(square(' fill="rgb(1, 2)"'), "has a 'fill' that isn't a colour")
        refused(square(' fill="#12345"'), "has a 'fill' that isn't a colour")
        for (const bad of ["rgb(., ., .)", "rgb(1, 2, -)", "hsl(+, 50%, 50%)", "rgba(1, 2, %, 1)"])
            refused(square(' stroke="' + bad + '"'), "has a 'stroke' that isn't a colour")
        verify(kept(square(' fill="rgb(10%, 20.5%, 30%)"')).ok)
    }

    // The colour written has no alpha: a paint's goes into its opacity.
    function test_paint_alpha_kept_as_opacity_data() {
        return [
            { tag: "rgba", paint: "rgba(0, 0, 0, 0)", opacity: "0" },
            { tag: "rgb with four", paint: "rgb(0,0,0,0.5)", opacity: "0.5" },
            { tag: "hsla percent", paint: "hsla(0, 0%, 0%, 25%)", opacity: "0.25" },
            { tag: "#rgba", paint: "#000a", opacity: "0.6667" },
            { tag: "#rrggbbaa", paint: "#00000080", opacity: "0.502" },
        ]
    }
    function test_paint_alpha_kept_as_opacity(data) {
        const r = kept(square(' fill="' + data.paint + '" stroke="' + data.paint + '"'))
        verify(r.svg.indexOf('fill="#ffffff" stroke="#ffffff" fill-opacity="' + data.opacity
                             + '" stroke-opacity="' + data.opacity + '"') >= 0, r.svg)
    }

    // Alpha and opacity are inherited apart, as SVG does.
    function test_paint_alpha_inherited() {
        let r = kept(svg('<g fill="rgba(0,0,0,.5)"><rect width="1" height="1"/><rect width="2" height="2" fill="red"/>'
                         + '<rect width="3" height="3" fill-opacity=".5"/></g>'))
        verify(r.svg.indexOf('<g fill="#ffffff" fill-opacity="0.5"><rect width="1" height="1"/>'
                             + '<rect width="2" height="2" fill="#ffffff" fill-opacity="1"/>'
                             + '<rect width="3" height="3" fill-opacity="0.25"/></g>') >= 0, r.svg)
        // An invisible hit area stays invisible.
        r = kept(svg('<rect width="24" height="24" fill="rgba(0,0,0,0)"/>'))
        verify(!r.draws, r.svg)
        verify(kept(svg('<rect width="24" height="24" fill-opacity="0"/>')).svg.indexOf('fill-opacity="0"') >= 0)
    }

    // CSS words, in any case.
    function test_keywords_in_any_case() {
        const r = kept(svg('<rect width="24PX" height="24" fill="NONE" stroke="Red" stroke-linecap="ROUND" fill-rule="EvenOdd"/>'
                           + '<rect width="1" height="1" display="None"/>'))
        verify(r.svg.indexOf('<rect width="24" height="24" fill="none" stroke="#ffffff" stroke-linecap="round" fill-rule="evenodd"/>') >= 0, r.svg)
        verify(r.svg.indexOf('width="1"') < 0, r.svg)
        refused(square(' visibility="Hidden"'), "hides parts with 'visibility'")
    }

    function test_styles_read_as_attributes() {
        const r = kept(square(' style="fill:none ; stroke: red; stroke-width: 3 !important; behavior: url(x); cursor: pointer"'))
        verify(r.svg.indexOf('<rect x="4" y="4" width="16" height="16" fill="none" stroke="#ffffff" stroke-width="3"/>') >= 0, r.svg)
        refused(square(' style="fill:\\72 ed"'), "escapes or comments")
        refused(square(' style="fill:/*x*/red"'), "escapes or comments")
    }

    function test_other_attributes_left_out() {
        const r = kept(svg('<path id="p" class="c" data-x="1" onload="alert(1)" onclick="x()" '
                           + 'xmlns:xlink="http://www.w3.org/1999/xlink" xlink:href="file:///etc/passwd" '
                           + 'href="https://example.com" color="red" d="M0 0h24v24z"/>', ' onload="alert(2)" version="1.1"'))
        for (const word of ["onload", "onclick", "href", "class", "data-x", "id=", "color=", "version", "passwd", "example"])
            verify(r.svg.indexOf(word) < 0, word + " in " + r.svg)
    }

    // Left out, but they change how it draws, so the author is told.
    function test_drawing_features_left_out_are_named() {
        const r = kept(svg('<g clip-path="url(#c)"><path d="M0 0h24v24z" stroke-dasharray="1 2" mask="none"/></g>'))
        compare(r.ignored, ["clip-path", "stroke-dasharray"])
        // An editor's defaults change nothing.
        compare(kept(square(' style="stroke-dasharray:none;stroke-dashoffset:0;paint-order:normal;marker:none"')).ignored, [])
        compare(kept(square(' paint-order="stroke"')).ignored, ["paint-order"])
        const p = parsed({ check: svg('<path d="M0 0h24v24z" filter="url(#f)"/>') }, true)
        verify(p.ok, p.errors)
        verify(contains(p.warnings, "'icons.check' isn't drawn with filter"), p.warnings)
    }

    function test_transforms_written_as_one_matrix() {
        let r = kept(svg('<g transform="translate(10 20) scale(2)"><rect width="4" height="4"/></g>'))
        verify(r.svg.indexOf('<g transform="matrix(2 0 0 2 10 20)">') >= 0, r.svg)
        r = kept(svg('<rect width="4" height="4" transform="rotate(90, 12, 12)"/>'))
        verify(r.svg.indexOf('transform="matrix(0 1 -1 0 24 0)"') >= 0, r.svg)
        verify(kept(svg('<rect width="4" height="4" transform="translate(0)"/>')).svg.indexOf("transform") < 0)
        for (const t of ["translate(1", "foo(1)", "matrix(1 2 3)", "scale(2000)", "translate(200000)", "skewX(90)"])
            refused(svg('<rect width="4" height="4" transform="' + t + '"/>'), "has a 'transform' it can't use")
    }

    // Browsers turn the root's around its middle, in pixels: no one place.
    function test_root_transform_refused() {
        refused(svg('<rect width="4" height="4"/>', ' transform="scale(0.5)"'),
                "has a 'transform' on its <svg>; put it on a <g> inside")
        refused(svg('<rect width="4" height="4"/>', ' style="transform: scale(0.5)"'),
                "<svg> has a 'transform' in 'style'; use the attribute")
        const r = kept(svg('<g transform="scale(0.5)"><rect width="4" height="4"/></g>'))
        verify(r.svg.indexOf('<g transform="matrix(0.5 0 0 0.5 0 0)"><rect width="4" height="4"/></g>') >= 0, r.svg)
    }

    // Drawn at least a pixel a side, so never at an endless scale.
    function test_viewBox_too_small_to_draw() {
        for (const box of ["0 0 1e-310 1e-310", "0 0 1e-300 1", "0 0 24 0.01"]) {
            const side = box.split(" ")[2]
            refused('<svg xmlns="http://www.w3.org/2000/svg" viewBox="' + box + '"><path d="M0 0H' + side + 'V0.01z"/></svg>',
                    "has a 'viewBox' too small or too narrow to draw")
        }
        verify(kept('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1e-30 1e-30"><path d="M0 0H1e-30V1e-30z"/></svg>')
               .svg.indexOf('width="24" height="24"') >= 0)
    }

    // CSS's transform has its own syntax and origin: refused, not dropped.
    function test_style_transform_refused() {
        refused(svg('<g style="fill: red; transform: scale(0.5)"><rect width="4" height="4"/></g>'),
                "<g> has a 'transform' in 'style'; use the attribute")
        refused(svg('<rect width="4" height="4" style="TRANSFORM:rotate(45deg)"/>'),
                "<rect> has a 'transform' in 'style'; use the attribute")
    }

    // Each is limited, and so are they all together.
    function test_transforms_limited_together() {
        refused(svg('<g transform="scale(100)"><g transform="scale(100)"><rect width="0.0001" height="0.0001"/></g></g>'),
                "<g> has 'transform's that together scale or move it too far")
        verify(kept(svg('<g transform="scale(100)"><g transform="scale(0.01)"><rect width="4" height="4"/></g></g>')).ok)
    }

    // Further out it would only cost time to draw: within twice its
    // viewBox's side of it.
    function test_shapes_stay_near_the_viewBox() {
        const far = "draws far outside the 'viewBox'"
        verify(kept(svg('<rect x="-48" y="60" width="12" height="12"/>')).ok)
        refused(svg('<rect x="70" width="4" height="4"/>'), "<rect> " + far)
        refused(svg('<circle cx="12" cy="12" r="61"/>'), "<circle> " + far)
        refused(svg('<line x2="-50"/>'), "<line> " + far)
        refused(svg('<polyline points="0 0 0 -49"/>'), "<polyline> " + far)
        refused(svg('<path d="M0 0C0 0 100 0 1 1"/>'), "<path> " + far)
        refused(svg('<g transform="translate(1000)"><rect width="1" height="1"/></g>'), far)
        // A smooth curve's reflected control points too.
        verify(kept(svg('<path d="M0 0Q0 60 24 0"/>')).ok)
        refused(svg('<path d="M0 0Q0 60 24 0T48 0"/>'), far)
        refused(svg('<path d="M0 0C0 0 0 60 24 0S48 0 48 0"/>'), far)
        // Arcs as drawn: a wide radius bending a little is near.
        verify(kept(svg('<path d="M2 12A100 100 0 0 1 22 12"/>')).ok)
        refused(svg('<path d="M2 12A100 100 0 1 1 22 12"/>'), far)
        refused(svg('<path d="M12 0a1 100 90 0 1 0 2"/>'), far)
        // Near its own viewBox, wherever that is.
        verify(kept(svg('<rect x="1000" y="1000" width="24" height="24"/>').replace('viewBox="0 0 24 24"', 'viewBox="1000 1000 24 24"')).ok)
    }

    // What is kept reads again the same, so an installed icon loads as
    // it was installed; one too large once written again is refused.
    function test_read_again_the_same() {
        const icons = [tick, alert, square(' fill="#0008" stroke="rgba(1,2,3,.3)" stroke-opacity=".7"'),
                       svg('<g transform="translate(1)"><g transform="rotate(30 12 12)" fill-opacity=".5">'
                           + '<path d="M0 0a0 1 0 0 1 4 4"/></g></g>'),
                       svg('<g transform="scale(2)">' + new Array(14).fill('<g>').join("") + new Array(15).fill('</g>').join(""))]
        for (const text of icons)
            for (const name of ["check", "workspace", "triangleDown"]) {
                const once = kept(text, name).svg
                compare(kept(once, name).svg, once)
            }
        const zigzag = svg('<path d="M12 12' + new Array(1023).fill("l.5.5l-.5-.5").join("") + '"/>')
        verify(zigzag.length < 16 * 1024, zigzag.length)
        refused(zigzag, "is larger than 16 KiB once written again")
    }

    // Parts that draw nothing are left out, whatever they hold.
    function test_unused_parts_left_out() {
        const r = kept('<?xml version="1.0" encoding="UTF-8"?>'
                       + '<svg xmlns="http://www.w3.org/2000/svg" xmlns:sodipodi="http://sodipodi.sourceforge.net/DTD/sodipodi-0.dtd" viewBox="0 0 24 24">'
                       + '<title>t</title><desc>d</desc><metadata><x/></metadata>'
                       + '<defs><linearGradient id="g"/><clipPath id="c"><rect/></clipPath><script>alert(1)</script></defs>'
                       + '<sodipodi:namedview><script/></sodipodi:namedview>'
                       + '<path d="M0 0h24v24z"/><path display="none" d="M0 0h1v1z"/>'
                       + '<path d=""/></svg>')
        compare(r.svg, '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" '
                + 'fill="#ffffff"><path d="M 0 0 h 24 v 24 z"/></svg>')
        compare(kept(svg('<defs><style>.a{fill:none}</style></defs><path class="a" d="M0 0h24v24z"/>')).ignored, ["<style>"])
    }

    function test_elements_refused_data() {
        return ["script", "image", "use", "style", "text", "foreignObject", "a", "animate", "set",
                "animateTransform", "linearGradient", "pattern", "mask", "clipPath", "filter", "symbol",
                "switch", "svg", "iframe"].map(function (e) { return { tag: e, element: e } })
    }
    function test_elements_refused(data) {
        refused(svg('<' + data.element + '/>'), "has a <" + data.element + ">, which icons can't use")
        // Inside a group too.
        refused(svg('<g><g><' + data.element + '/></g></g>'), "has a <" + data.element + ">")
    }

    function test_documents_refused() {
        refused('<g/>', "isn't an <svg>")
        refused('<!DOCTYPE svg [<!ENTITY a "aaaa">]><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">&a;</svg>',
                "has a DOCTYPE")
        refused('<?xml-stylesheet href="x.css"?>' + square(), "processing instruction")
        refused(svg('<?php x ?>'), "processing instruction")
        refused(svg('&a;'), "")
        refused(svg('<path d="M0 0">'), "isn't well-formed XML")
        refused(square() + square(), "isn't well-formed XML")
        refused("", "isn't well-formed XML")
        refused("just text", "isn't well-formed XML")
        refused(svg('<path d="M0 0h24v24z"/>', ' visibility="hidden"'), "hides parts with 'visibility'")
    }

    function test_limits() {
        refused(svg(new Array(257).fill('<rect width="1" height="1"/>').join("")), "has more than 256 elements")
        verify(kept(svg(new Array(255).fill('<rect width="1" height="1"/>').join(""))).ok)
        refused(svg(new Array(16).fill('<g>').join("") + new Array(16).fill('</g>').join("")), "nests deeper than 16")
        verify(kept(svg(new Array(15).fill('<g>').join("") + new Array(15).fill('</g>').join(""))).ok)
        refused(svg('<path d="M0 0' + new Array(2048).fill("l1 0").join("") + '"/>'), "has more than 2048 path segments")
        verify(kept(svg('<path d="M0 0' + new Array(2047).fill(0).map((_, i) => i % 2 ? "l-1 0" : "l1 0").join("") + '"/>')).ok)
        refused(svg('<polyline points="' + new Array(2049).fill("1 1").join(" ") + '"/>'), "has more than 2048 path segments")
        refused(svg('<!--' + new Array(16 * 1024).join("x") + '-->'), "is larger than 16 KiB")
        refused(svg("", "").replace('viewBox="0 0 24 24"', 'viewBox="0 0 5000 24"'), "has a 'viewBox' larger than 4096")
        refused(svg("").replace(' viewBox="0 0 24 24"', ""), "has no 'viewBox' it can read")
        refused(svg("").replace('viewBox="0 0 24 24"', 'viewBox="0 0 24"'), "has no 'viewBox' it can read")
        refused(svg("").replace('viewBox="0 0 24 24"', 'viewBox="0 0 0 24"'), "has no 'viewBox' it can read")
        refused(square(' stroke-width="5000"'), "has a 'stroke-width' that isn't a number from 0 to 4096")
        // Its size, without a viewBox.
        verify(kept('<svg xmlns="http://www.w3.org/2000/svg" width="48px" height="24"><rect width="48" height="24"/></svg>')
               .svg.indexOf('width="24" height="12" viewBox="0 0 48 24"') >= 0)
    }

    function test_draws_nothing_refused_when_shared() {
        const outside = svg('<rect x="30" y="30" width="4" height="4"/>')
        const r = ThemeTestHelper.iconSanitized(outside, "check")
        verify(r.ok && !r.draws)
        let p = parsed({ check: outside, close: svg("") }, true)
        verify(!p.ok)
        verify(contains(p.errors, "'icons.check' draws nothing"), p.errors)
        verify(contains(p.errors, "'icons.close' draws nothing"), p.errors)
        // Read again when installed, without drawing it.
        p = parsed({ check: outside }, false)
        verify(p.ok)
        compare(Object.keys(p.theme.icons), ["check"])
    }

    // ===== Installed and shown =====

    function test_install_shows_the_pack_by_name() {
        const res = ThemeManager.install(shared({ check: tick, warning: alert }))
        verify(res.ok, res.errors)
        const stored = JSON.parse(ThemeTestHelper.readFile(ThemeTestHelper.installed("test.icons/theme.json")))
        compare(stored.icons.check, kept(tick).svg)
        compare(Object.keys(stored.icons).sort(), ["check", "warning"])

        verify(/^qrc:.*check\.svg$/.test(String(LogosIcons.check)))
        compare(Theme.icons, ({}))
        verify(ThemeManager.select("test.icons"))
        compare(Object.keys(Theme.icons).sort(), ["check", "warning"])
        verify(packUrl(LogosIcons.check), LogosIcons.check)
        verify(packUrl(LogosIcons.warning), LogosIcons.warning)
        verify(String(LogosIcons.check) !== String(LogosIcons.warning))
        verify(/^qrc:.*close\.svg$/.test(String(LogosIcons.close)))

        const image = ThemeTestHelper.iconImage(LogosIcons.check, 48, 48)
        verify(image.ok)
        compare(image.width, 48)
        verify(image.shown > 100, image.shown)
        compare(String(image.colour), "#ffffff")

        verify(ThemeManager.select("dark"))
        verify(/^qrc:.*check\.svg$/.test(String(LogosIcons.check)))
    }

    function test_views_show_the_pack() {
        verify(ThemeManager.install(shared({ check: tick })).ok)
        verify(ThemeManager.select("test.icons"))
        const image = createTemporaryQmlObject(
            'import QtQuick; import Logos.Icons; Image { width: 24; height: 24; sourceSize: Qt.size(47, 47); source: LogosIcons.check }',
            testCase)
        // Drawn off the GUI thread, though the Image doesn't ask for it.
        verify(!image.asynchronous)
        compare(image.status, Image.Loading)
        tryCompare(image, "status", Image.Ready)
        verify(packUrl(image.source))
        compare(image.implicitWidth, 47)
    }

    // An app's view is an engine of its own: using LogosIcons there brings
    // the provider with it, and an engine without the design system has none.
    function test_apps_engines_show_the_pack() {
        verify(ThemeManager.install(shared({ check: tick })).ok)
        verify(ThemeManager.select("test.icons"))
        const shown = ThemeTestHelper.imageInAnotherEngine("LogosIcons.check", true, 47)
        compare(shown.status, "ready")
        verify(packUrl(shown.source), shown.source)
        compare(shown.source, String(LogosIcons.check))
        compare(shown.width, 47)
        ignoreWarning(/Invalid image provider: image:\/\/logos-icons\//)
        compare(ThemeTestHelper.imageInAnotherEngine(JSON.stringify(shown.source), false, 47).status, "error")
    }

    SignalSpy { id: iconsSpy; target: ThemeRegistry; signalName: "iconsChanged" }

    function test_icons_follow_preview_and_removal() {
        verify(ThemeManager.install(shared({ check: tick })).ok)
        iconsSpy.clear()
        verify(ThemeManager.preview("test.icons"))
        compare(iconsSpy.count, 1)
        verify(packUrl(LogosIcons.check))
        ThemeManager.endPreview()
        compare(iconsSpy.count, 2)
        verify(/^qrc:.*check\.svg$/.test(String(LogosIcons.check)))

        verify(ThemeManager.select("test.icons"))
        compare(iconsSpy.count, 3)
        verify(ThemeManager.remove("test.icons").ok)
        compare(iconsSpy.count, 4)
        compare(Theme.icons, ({}))
        verify(/^qrc:.*check\.svg$/.test(String(LogosIcons.check)))
    }

    function test_a_changed_icon_gets_a_new_url() {
        verify(ThemeManager.install(shared({ check: tick, list: tick })).ok)
        verify(ThemeManager.select("test.icons"))
        const first = String(LogosIcons.check)
        // The same shape in another icon's colour draws differently.
        verify(first !== String(LogosIcons.list))
        const res = ThemeManager.install(shared({ check: square() }, "v2.theme.json"), "test.icons")
        verify(res.ok, res.errors)
        verify(packUrl(LogosIcons.check))
        verify(String(LogosIcons.check) !== first)
        // What is no longer listed isn't served.
        verify(!ThemeTestHelper.iconImage(first, 24, 24).ok)
        verify(ThemeTestHelper.iconImage(LogosIcons.check, 24, 24).ok)
    }

    function test_provider_takes_keys_only() {
        const fourToOne = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 10"><path d="M0 0H40V10z"/></svg>'
        verify(ThemeManager.install(shared({ check: tick, triangleUp: fourToOne })).ok)
        verify(ThemeManager.select("test.icons"))
        const key = String(LogosIcons.check).split("/").pop()
        verify(ThemeTestHelper.iconImage("image://logos-icons/" + key, 24, 24).ok)
        // %0A: a newline once decoded.
        for (const id of [key.toUpperCase(), key + "0", key + "%0A", key.slice(1), "../" + key, "check", ""])
            verify(!ThemeTestHelper.iconImage("image://logos-icons/" + id, 24, 24).ok, id)
        // Drawn within bounds, in its own proportions.
        let image = ThemeTestHelper.iconImage("image://logos-icons/" + key, 100000, 100000)
        compare(image.width, 1024)
        image = ThemeTestHelper.iconImage("image://logos-icons/" + key, 0, 0)
        compare(image.width, 24)
        image = ThemeTestHelper.iconImage("image://logos-icons/" + key, 48, 0)
        compare(image.height, 48)

        // One four times as wide as tall keeps that shape at any size asked.
        const wide = String(LogosIcons.triangleUp).split("/").pop()
        for (const [w, h, ow, oh] of [[100000, 100000, 1024, 256], [0, 0, 20, 5], [48, 0, 48, 12], [0, 48, 192, 48], [40, 40, 40, 10]]) {
            image = ThemeTestHelper.iconImage("image://logos-icons/" + wide, w, h)
            compare([image.width, image.height], [ow, oh], w + "x" + h)
        }
    }

    // A folder made by hand is read again as if shared: what can't be used
    // is dropped, with the rest of the theme kept.
    function test_folder_by_hand_read_again() {
        const d = doc({ check: svg('<script>alert(1)</script>'), close: tick, github: tick }, "test.hand")
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed("test.hand/theme.json"), JSON.stringify(d)))
        ThemeTestHelper.startAgain()
        verify(ThemeManager.select("test.hand"))
        compare(Object.keys(Theme.icons), ["close"])
        verify(/^qrc:.*check\.svg$/.test(String(LogosIcons.check)))
        verify(/^qrc:.*github\.svg$/.test(String(LogosIcons.github)))
    }
}
