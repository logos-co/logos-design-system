import QtQuick
import QtTest

import Logos.Theme
import LogosTests

// A theme's background picture (docs/themes.md, "Pictures"): read from a
// shared file by one decoder within limits, stored as its pixels alone, and
// given to the host only.
TestCase {
    name: "ThemePictures"

    // Dark first, so a test stopped by a failure leaves no theme shown.
    function init() {
        ThemeManager.select("dark")
        ThemeTestHelper.clearInstalled()
    }
    function cleanupTestCase() {
        ThemeManager.select("dark")
        ThemeTestHelper.clearInstalled()
    }

    function findTheme(id) {
        const list = ThemeRegistry.themes
        for (let i = 0; i < list.length; ++i)
            if (list[i].id === id)
                return list[i]
        return null
    }
    // A shared theme.json with `image` as its background picture, and
    // `extra` keys in the picture or `top` keys in the document.
    function shared(image, extra, top) {
        const doc = Object.assign({ formatVersion: 1, id: "test.picture", name: "Picture", author: "tests",
                                    mode: "dark", pictures: { background: Object.assign({ image: image }, extra || {}) } },
                                  top || {})
        const path = ThemeTestHelper.outside("picture.theme.json")
        verify(ThemeTestHelper.writeFile(path, JSON.stringify(doc)))
        return ThemeTestHelper.url(path)
    }
    function grey(format) {
        return ThemeTestHelper.pictureUrl(format || "jpeg", 64, 48, "#303030", "#202020")
    }
    function installed(rel) {
        return ThemeTestHelper.installed("test.picture/" + rel)
    }
    // JPEG is lossy: a few steps either way.
    function near(actual, expected, what) {
        const a = Qt.color(actual), e = Qt.color(expected)
        const d = Math.max(Math.abs(a.r - e.r), Math.abs(a.g - e.g), Math.abs(a.b - e.b)) * 255
        verify(d <= 4, (what || "") + ": " + actual + " is not near " + expected)
    }
    // A palette, and the styles, with none of the see-through layers a
    // style draws by default: a selected row's 'primary' at 18%, a hover's
    // 'backgroundMuted'. For a test of one colour alone.
    function withoutLayers(palette) {
        return { palette: Object.assign({ backgroundMuted: "#00000000" }, palette),
                 components: { listItem: { backgroundSelected: "#00000000" },
                               table: { backgroundSelected: "#00000000" } } }
    }
    function errorsOf(url) {
        return ThemeManager.check(url).errors.join("; ")
    }
    function storedStrength() {
        return JSON.parse(ThemeTestHelper.readFile(installed("theme.json"))).pictures.background.tintStrength
    }
    // WCAG's contrast ratio of two opaque colours.
    function contrastOf(a, b) {
        const lum = c => {
            const lin = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
            c = Qt.color(c)
            return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
        }
        const la = lum(a), lb = lum(b)
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
    }

    // ----- install -----

    function test_install_stores_the_pixels_beside_a_small_file() {
        const r = ThemeManager.install(shared(grey()))
        verify(r.ok, r.errors.join("; "))
        compare(r.warnings, [])
        compare(ThemeTestHelper.entriesOf(ThemeTestHelper.installed("test.picture")),
                ["background.jpg", "theme.json"])
        const text = ThemeTestHelper.readFile(installed("theme.json"))
        verify(text.indexOf("data:") < 0)
        const doc = JSON.parse(text)
        compare(doc.pictures.background.image, "background.jpg")
        compare(doc.pictures.background.fit, "cover")
        compare(doc.pictures.background.tintStrength, 0)
        compare(doc.pictures.background.sha256, ThemeTestHelper.sha256Of(installed("background.jpg")))
        const info = ThemeTestHelper.imageInfo(installed("background.jpg"))
        verify(info.ok)
        compare(info.width, 64)
        compare(info.height, 48)
        near(info.top, "#303030", "top")
        near(info.bottom, "#202020", "bottom")
    }

    // Only the picture's own keys are kept, other slots dropped; written
    // compactly, so a theme within 64 KiB stays within it.
    function test_only_the_picture_is_kept() {
        const r = ThemeManager.install(shared(grey(), { tint: "#0b1e2d", opacity: 0.5 },
            { notes: Array(12000).fill(1),
              pictures: { background: { image: grey(), tint: "#0b1e2d", opacity: 0.5 }, workspace: { image: grey("png") } } }))
        verify(r.ok, r.errors.join("; "))
        const text = ThemeTestHelper.readFile(installed("theme.json"))
        verify(text.indexOf("data:") < 0)
        const doc = JSON.parse(text)
        compare(Object.keys(doc.pictures), ["background"])
        compare(Object.keys(doc.pictures.background).sort(), ["fit", "image", "sha256", "tint", "tintStrength"])
        compare(doc.pictures.background.tint, "#0B1E2D")
        compare(doc.notes.length, 12000)
        // Other slots alone: no pictures at all.
        verify(ThemeManager.install(shared(grey(), {}, { pictures: { workspace: { image: grey() } } }),
                                    "test.picture").ok)
        const alone = ThemeTestHelper.readFile(installed("theme.json"))
        compare(JSON.parse(alone).pictures, undefined)
        verify(alone.indexOf("data:") < 0 && alone.indexOf("\n") < 0, alone)
        compare(ThemeTestHelper.entriesOf(ThemeTestHelper.installed("test.picture")), ["theme.json"])
    }

    // Apps see whether a theme has a picture, nothing more; the host gets a
    // URL for it.
    function test_apps_see_only_that_there_is_a_picture() {
        verify(ThemeManager.install(shared(grey())).ok)
        const t = findTheme("test.picture")
        verify(t.hasPicture)
        compare(t.pictures, undefined)
        const seen = JSON.stringify(t)
        verify(seen.indexOf("background.jpg") < 0 && seen.indexOf("logos-theme") < 0, seen)
        verify(String(ThemeManager.pictureOf("test.picture")).indexOf("image://logos-theme/test.picture/") === 0)
        compare(String(ThemeManager.pictureOf("dark")), "")
    }

    // Qt keeps one image cache per process and looks in it before an
    // engine's providers. The host shows the picture uncached, so an engine
    // without the provider, as an app's, gets nothing for its URL.
    function test_an_engine_without_the_provider_gets_nothing() {
        verify(ThemeManager.install(shared(grey())).ok)
        const url = ThemeManager.pictureOf("test.picture")
        compare(ThemeTestHelper.statusElsewhere(url, false, 32), "host ready, elsewhere error")
        // Why: cached, it would reach any engine. At another size, as Qt
        // keeps it cached for later.
        compare(ThemeTestHelper.statusElsewhere(url, true, 48), "host ready, elsewhere ready")
    }

    // Its URL changes with whatever changes the picture as shown, so no
    // image cache keeps the old one.
    function test_the_url_changes_with_what_shows() {
        verify(ThemeManager.install(shared(grey(), { tint: "#000000" })).ok)
        const first = String(ThemeManager.pictureOf("test.picture"))
        verify(ThemeManager.install(shared(grey(), { tint: "#000000" }), "test.picture").ok)
        compare(String(ThemeManager.pictureOf("test.picture")), first, "the same")
        verify(ThemeManager.install(shared(grey(), { tint: "#101010" }), "test.picture").ok)
        const tinted = String(ThemeManager.pictureOf("test.picture"))
        verify(tinted !== first, "another tint")
        verify(ThemeTestHelper.providerImage(tinted, 10, 10).ok)
        compare(ThemeTestHelper.providerImage(first, 10, 10).ok, false, "an old URL")
        verify(ThemeManager.install(shared(grey(), { tint: "#101010", tintStrength: 0.5 }), "test.picture").ok)
        const stronger = String(ThemeManager.pictureOf("test.picture"))
        verify(stronger !== tinted, "another strength")
        verify(ThemeManager.install(shared(grey(), { tint: "#101010", tintStrength: 0.5 },
                                           { palette: { text: "#F0F0F0" } }), "test.picture").ok)
        verify(String(ThemeManager.pictureOf("test.picture")) !== stronger, "other colours")
    }

    function test_picture_follows_the_current_theme() {
        verify(ThemeManager.install(shared(grey())).ok)
        const spy = createTemporaryObject(spyComponent, this, { target: ThemeManager, signalName: "pictureChanged" })
        verify(ThemeManager.select("test.picture"))
        verify(spy.count > 0)
        compare(String(ThemeManager.picture), String(ThemeManager.pictureOf("test.picture")))
        verify(ThemeManager.select("dark"))
        compare(String(ThemeManager.picture), "")
    }
    Component {
        id: spyComponent
        SignalSpy {}
    }

    // A see-through PNG is laid over the page's colour and stored as JPEG.
    function test_png_is_stored_as_an_opaque_jpeg() {
        const r = ThemeManager.install(shared(ThemeTestHelper.pictureUrl("png", 40, 40, "#00000000", "#FF0000"),
                                              {}, { palette: { background: "#102030" } }))
        verify(r.ok, r.errors.join("; "))
        const info = ThemeTestHelper.imageInfo(installed("background.jpg"))
        verify(info.ok)
        near(info.top, "#102030", "see-through part")
        near(info.bottom, "#FF0000", "opaque part")
    }

    // Texts, EXIF and colour profiles stay behind: the copy is the pixels.
    function test_metadata_doesnt_come_along() {
        const formats = ["jpeg", "png"]
        for (let i = 0; i < formats.length; ++i) {
            const picture = ThemeTestHelper.pictureUrl(formats[i], 32, 32, "#C06040", "#C06040", true)
            if (formats[i] === "jpeg") {
                const source = ThemeTestHelper.jpegMarkers(picture)
                verify(source.indexOf("E1") >= 0 && source.indexOf("E2") >= 0 && source.indexOf("FE") >= 0,
                       "the source has EXIF, a profile and a comment: " + source)
            }
            const r = ThemeManager.install(shared(picture), "test.picture")
            verify(r.ok, r.errors.join("; "))
            const stored = ThemeTestHelper.jpegMarkers(installed("background.jpg"))
            verify(stored.indexOf("E1") < 0 && stored.indexOf("E2") < 0 && stored.indexOf("FE") < 0,
                   formats[i] + ": " + stored)
            const info = ThemeTestHelper.imageInfo(installed("background.jpg"))
            compare(info.texts, [], formats[i])
            verify(!info.profile, formats[i])
            // Its colours as they showed, in sRGB.
            near(info.top, ThemeTestHelper.fromDisplayP3("#C06040"), formats[i] + " in sRGB")
        }
        const p3 = ThemeTestHelper.fromDisplayP3("#C06040")
        verify(Math.abs(p3.r - 0xC0 / 255) * 255 > 8, "Display P3 and sRGB differ here: " + p3)
    }

    // A photo taken sideways is stored upright, without the EXIF that turned it.
    function test_a_turned_photo_is_stored_upright() {
        const r = ThemeManager.install(shared(ThemeTestHelper.orientedJpegUrl(64, 32, 6)))
        verify(r.ok, r.errors.join("; "))
        const info = ThemeTestHelper.imageInfo(installed("background.jpg"))
        compare(info.width, 32)
        compare(info.height, 64)
    }

    // Reinstalled without one, the picture goes with the old folder.
    function test_reinstalling_without_a_picture_drops_it() {
        verify(ThemeManager.install(shared(grey())).ok)
        const plain = ThemeTestHelper.outside("plain.theme.json")
        verify(ThemeTestHelper.writeFile(plain, JSON.stringify({ formatVersion: 1, id: "test.picture",
                                                                 name: "Picture", author: "tests", mode: "dark" })))
        verify(ThemeManager.install(ThemeTestHelper.url(plain), "test.picture").ok)
        compare(ThemeTestHelper.entriesOf(ThemeTestHelper.installed("test.picture")), ["theme.json"])
        verify(!findTheme("test.picture").hasPicture)
        compare(String(ThemeManager.pictureOf("test.picture")), "")
    }

    // ----- what's refused -----

    // The format the file names, checked by its magic bytes, read by that
    // decoder alone: nothing else hides behind it.
    function test_a_picture_is_read_by_its_own_decoder_only() {
        const svg = "data:image/png;base64," + Qt.btoa("<svg xmlns='http://www.w3.org/2000/svg' width='9' height='9'/>")
        verify(errorsOf(shared(svg)).indexOf("'pictures.background.image' isn't a PNG picture") >= 0, errorsOf(shared(svg)))
        const jpegAsPng = "data:image/png;" + grey("jpeg").split(";")[1]
        verify(errorsOf(shared(jpegAsPng)).indexOf("isn't a PNG picture") >= 0, errorsOf(shared(jpegAsPng)))
        const pngAsJpeg = "data:image/jpeg;" + grey("png").split(";")[1]
        verify(errorsOf(shared(pngAsJpeg)).indexOf("isn't a JPEG picture") >= 0, errorsOf(shared(pngAsJpeg)))
        const others = ["data:image/gif;base64,R0lGODlhAQABAAAAACw=", "data:image/svg+xml;base64,PHN2Zy8+",
                        "background.jpg", "https://example.com/a.jpg"]
        for (let i = 0; i < others.length; ++i)
            verify(errorsOf(shared(others[i])).indexOf("'pictures.background.image' must be \"data:image/jpeg;base64,…\"") >= 0,
                   others[i] + ": " + errorsOf(shared(others[i])))
        compare(ThemeTestHelper.installedEntries(), [])
    }

    // Base64 that reads one way only; line breaks are fine.
    function test_base64_must_be_canonical() {
        const good = grey("jpeg")
        const head = "data:image/jpeg;base64,", body = good.slice(head.length)
        // "+/8=" is canonical: it reads, as bytes that aren't a JPEG.
        verify(errorsOf(shared(head + "+/8=")).indexOf("'pictures.background.image' isn't a JPEG picture") >= 0,
               errorsOf(shared(head + "+/8=")))
        const bad = ["-_8=", "+/8", "QQ", "QR==", "Zm9v=", "Zm9v!", ""]
        for (let i = 0; i < bad.length; ++i)
            verify(errorsOf(shared(head + bad[i])).indexOf("'pictures.background.image' isn't valid base64") >= 0,
                   bad[i] + ": " + errorsOf(shared(head + bad[i])))
        const wrapped = body.match(/.{1,76}/g).join("\n")
        const r = ThemeManager.check(shared(head + wrapped))
        verify(r.ok, r.errors.join("; "))
    }

    // Refused from the header, before any decoding.
    function test_big_or_slow_pictures_are_refused_unread() {
        compare(ThemeManager.check(shared(ThemeTestHelper.pngHeaderUrl(20000, 20000))).errors,
                ["'pictures.background.image' is 20000 × 20000 pixels; at most 3840 a side"])
        compare(ThemeManager.check(shared(ThemeTestHelper.pngHeaderUrl(3841, 10))).errors,
                ["'pictures.background.image' is 3841 × 10 pixels; at most 3840 a side"])
        compare(ThemeManager.check(shared(ThemeTestHelper.jpegScansUrl(500))).errors,
                ["'pictures.background.image' has 500 scans; at most 32"])
        compare(ThemeManager.check(shared(ThemeTestHelper.jpegScansUrl(33))).errors,
                ["'pictures.background.image' has 33 scans; at most 32"])
        // Segments the decoder reads past, which a walk of them wouldn't.
        const hidden = ["FFE30000", "FFE30001", "FF00", "FFE300020000"]
        for (let i = 0; i < hidden.length; ++i)
            compare(ThemeManager.check(shared(ThemeTestHelper.jpegScansUrl(500, hidden[i]))).errors,
                    ["'pictures.background.image' has 500 scans; at most 32"], hidden[i])
    }

    // A PNG's decoder sees only the chunks that draw it: no text to inflate.
    function test_png_text_never_reaches_the_decoder() {
        const picture = ThemeTestHelper.pictureUrl("png", 16, 16, "#405060", "#405060", true)
        compare(ThemeTestHelper.decodedTexts(picture, true).sort(), ["Comment", "GPS"])
        compare(ThemeTestHelper.decodedTexts(picture), [])
        verify(ThemeManager.check(shared(ThemeTestHelper.pngEdited(grey("png"), "", 0))).ok)
        // Refused before decoding: the decoder's own refusal would say why.
        compare(ThemeManager.check(shared(ThemeTestHelper.pngEdited(grey("png"), "tEXt", 0))).errors,
                ["'pictures.background.image' can't be read"], "a chunk before the header")
        compare(ThemeManager.check(shared(ThemeTestHelper.pngEdited(grey("png"), "", 100))).errors,
                ["'pictures.background.image' can't be read"], "a chunk longer than the file")
    }

    // A PNG's colour profile is kept, and inflated by the decoder: over
    // 64 KiB compressed, it is refused unread.
    function test_a_big_colour_profile_is_refused_unread() {
        const png = ThemeTestHelper.pictureUrl("png", 16, 16, "#303030", "#303030")
        compare(errorsOf(shared(ThemeTestHelper.pngWithProfile(png, 1024, 64 * 1024 + 1))),
                "'pictures.background.image' has a colour profile over 64 KiB")
        const atLimit = errorsOf(shared(ThemeTestHelper.pngWithProfile(png, 1024, 64 * 1024)))
        verify(atLimit.indexOf("colour profile") < 0, atLimit)
    }

    // One within it that says it inflates to 32 MiB is the decoder's to
    // refuse: it does, and the picture reads without it.
    function test_a_profile_that_would_inflate_far_is_dropped() {
        const png = ThemeTestHelper.pictureUrl("png", 16, 16, "#303030", "#303030")
        const r = ThemeManager.install(shared(ThemeTestHelper.pngWithProfile(png, 32 * 1024 * 1024, 0)))
        verify(r.ok, r.errors.join("; "))
        near(ThemeTestHelper.imageInfo(installed("background.jpg")).top, "#303030")
    }

    // A header that says it's fine over data that isn't is refused at decoding.
    function test_a_broken_picture_is_refused() {
        const r = ThemeManager.check(shared(ThemeTestHelper.pngHeaderUrl(16, 16)))
        verify(!r.ok)
        verify(r.errors.join().indexOf("'pictures.background.image' can't be read") === 0, r.errors.join("; "))
    }

    // A shared file may be 6 MiB for its picture; installed, the rest of it
    // stays within 64 KiB.
    function test_size_limits() {
        const big = ThemeTestHelper.outside("big.theme.json")
        verify(ThemeTestHelper.writeFile(big, "{" + " ".repeat(6 * 1024 * 1024) + "}"))
        compare(ThemeManager.check(ThemeTestHelper.url(big)).errors, ["The file is larger than 6 MiB."])
        const padding = { notes: "x".repeat(70 * 1024) }
        compare(ThemeManager.check(shared(grey(), {}, padding)).errors,
                ["The theme is larger than 64 KiB without its picture."])
        const plain = ThemeTestHelper.outside("plain.theme.json")
        verify(ThemeTestHelper.writeFile(plain, JSON.stringify(Object.assign(
            { formatVersion: 1, id: "test.plain", name: "Plain", author: "tests", mode: "dark" }, padding))))
        compare(ThemeManager.check(ThemeTestHelper.url(plain)).errors, ["The file is larger than 64 KiB."])
        // Large outside its strings: refused unparsed, so no warning about
        // the unknown key.
        const r = ThemeManager.check(shared(grey(), {}, { notes: Array(40000).fill([0]) }))
        compare(r.errors, ["The theme is larger than 64 KiB without its picture."])
        compare(r.warnings, [])
    }

    // What needs no decoding is refused before the picture is decoded.
    function test_the_id_is_checked_before_the_picture() {
        compare(ThemeManager.check(shared(ThemeTestHelper.pngHeaderUrl(16, 16), {}, { id: "theme.ini" })).errors,
                ["The id \u201ctheme.ini\u201d is reserved."])
    }

    function test_odd_keys() {
        let r = ThemeManager.check(shared(grey(), { fit: "tile", opacity: 0.5, tintStrength: 2 }))
        verify(r.ok, r.errors.join("; "))
        const w = r.warnings.join("\n")
        verify(w.indexOf("'pictures.background.fit' isn't supported yet except \"cover\"; \"cover\" is used") >= 0, w)
        verify(w.indexOf("unknown key 'pictures.background.opacity' ignored") >= 0, w)
        verify(w.indexOf("'pictures.background.tintStrength' 2 is outside 0 to 1; clamped") >= 0, w)
        r = ThemeManager.check(shared(grey(), { tint: "#00000080" }))
        compare(r.errors, ["'pictures.background.tint' must be \"#RRGGBB\""])
        r = ThemeManager.check(shared(grey(), {}, { pictures: { workspace: { image: grey() } } }))
        verify(r.ok, r.errors.join("; "))
        verify(r.warnings.join().indexOf("unknown slot 'pictures.workspace' ignored") >= 0, r.warnings.join("; "))
        r = ThemeManager.check(shared(grey(), {}, { pictures: [] }))
        compare(r.errors, ["'pictures' is not an object"])
    }

    // ----- readability -----

    // Text must read on every part of the picture: install raises the tint
    // until it does, and says so. One strong enough already is kept.
    function test_the_tint_is_raised_until_text_reads() {
        const half = ThemeTestHelper.pictureUrl("png", 64, 64, "#FFFFFF", "#000000")
        const r = ThemeManager.install(shared(half, { tint: "#000000" }))
        verify(r.ok, r.errors.join("; "))
        // 'text' reads at 0.54; 'error', a mid-tone red, needs 0.77 for 3:1,
        // and 'textTertiary' on a selected row 0.78.
        compare(r.warnings, ["'pictures.background.tintStrength' raised from 0 to 0.78, so text reads on the picture"])
        compare(JSON.parse(ThemeTestHelper.readFile(installed("theme.json"))).pictures.background.tintStrength, 0.78)
        const strong = ThemeManager.install(shared(half, { tint: "#000000", tintStrength: 0.8 }), "test.picture")
        verify(strong.ok, strong.errors.join("; "))
        compare(strong.warnings, [])
        compare(JSON.parse(ThemeTestHelper.readFile(installed("theme.json"))).pictures.background.tintStrength, 0.8)
    }

    // Where the other colours read as well as `text`, `text` sets it: 4.5:1.
    function test_text_needs_more_than_the_rest() {
        const white = { text: "#FFFFFF", textSecondary: "#FFFFFF", textTertiary: "#FFFFFF", textSubtle: "#FFFFFF",
                        error: "#FFFFFF", warning: "#FFFFFF", success: "#FFFFFF", info: "#FFFFFF", primary: "#FFFFFF" }
        const r = ThemeManager.install(shared(ThemeTestHelper.pictureUrl("png", 16, 16, "#FFFFFF", "#FFFFFF"),
                                              { tint: "#000000" }, withoutLayers(white)))
        verify(r.ok, r.errors.join("; "))
        compare(r.warnings, ["'pictures.background.tintStrength' raised from 0 to 0.54, so text reads on the picture"])
    }

    // A colour that reads under 3:1 on the tint itself is held to what it
    // reads there: 'textTertiary' is 2.7:1 on #505050, and 2.9:1 here.
    function test_a_colour_is_held_to_what_it_reads_on_the_tint() {
        const r = ThemeManager.install(shared(ThemeTestHelper.pictureUrl("png", 16, 16, "#4C4C4C", "#4C4C4C"),
                                              { tint: "#505050" }))
        verify(r.ok, r.errors.join("; "))
        compare(r.warnings, [])
        compare(JSON.parse(ThemeTestHelper.readFile(installed("theme.json"))).pictures.background.tintStrength, 0)
    }

    // A fine pattern is read by its light and dark pixels, not their average.
    function test_a_fine_pattern_is_read_pixel_by_pixel() {
        const r = ThemeManager.install(shared(ThemeTestHelper.checkerUrl("png", 256, 256, 1, "#FFFFFF", "#000000"),
                                              { tint: "#000000" }))
        verify(r.ok, r.errors.join("; "))
        compare(r.warnings, ["'pictures.background.tintStrength' raised from 0 to 0.78, so text reads on the picture"])
    }

    // The same under a light tint, for dark text: the dark squares count.
    // White pages, black text and primary.
    function lightPalette() {
        const light = { primary: "#000000" }
        const surfaces = ["background", "backgroundSecondary", "backgroundTertiary", "backgroundElevated",
                          "backgroundInset", "backgroundButton", "surface", "surfaceRaised", "surfaceRecessed"]
        const texts = ["text", "textSecondary", "textTertiary", "textSubtle", "error", "warning", "success", "info"]
        surfaces.forEach(t => light[t] = "#FFFFFF")
        texts.forEach(t => light[t] = "#000000")
        return light
    }
    function test_a_fine_pattern_under_a_light_tint() {
        const r = ThemeManager.install(shared(ThemeTestHelper.checkerUrl("png", 256, 256, 1, "#FFFFFF", "#000000"),
                                              { tint: "#FFFFFF" }, withoutLayers(lightPalette())))
        verify(r.ok, r.errors.join("; "))
        compare(r.warnings.filter(w => w.indexOf("tintStrength") >= 0),
                ["'pictures.background.tintStrength' raised from 0 to 0.46, so text reads on the picture"])
    }

    // Text with alpha is bounded over the whole part, not sampled: here five
    // samples from its darkest to its lightest read 3:1, and one pixel 2.7:1.
    function test_text_with_alpha_reads_on_every_pixel() {
        const palette = lightPalette()
        palette.error = "#1405DB8D"
        const r = ThemeManager.install(shared(ThemeTestHelper.checkerUrl("png", 128, 128, 1, "#82B7CB", "#CDE81A"),
                                              { tint: "#FFFFFF" }, { palette: palette }))
        verify(r.ok, r.errors.join("; "))
        verify(r.warnings.join().indexOf("'pictures.background.tintStrength' raised from 0 to") >= 0,
               r.warnings.join("; "))
    }

    // The host paints the tint as the strength was reckoned, to the level.
    function test_the_tint_is_painted_as_reckoned() {
        compare(String(ThemeTestHelper.tintedPixel("#ECECEC", "#010101", 0.5)), "#767676")
        compare(String(ThemeTestHelper.tintedPixel("#ECECEC", "#010101", 0)), "#ececec")
    }

    // Measured as it shows: a see-through picture over the page's colour.
    function test_a_see_through_picture_is_read_over_the_page() {
        const r = ThemeManager.install(shared(ThemeTestHelper.pictureUrl("png", 16, 16, "#00FFFFFF", "#00FFFFFF")))
        verify(r.ok, r.errors.join("; "))
        compare(r.warnings, [])
    }

    // What a host shows on the page reads on the picture too, each needing
    // more tint than the page alone: a style's label on the page, one on a
    // see-through surface when hovered, the page's or an app's text on a
    // see-through surface, a page bar under a gradient, and 'primary' at 2:1.
    function onGrey() {
        const palette = { background: "#000000", primary: "#FFFFFF" }
        const texts = ["text", "textSecondary", "textTertiary", "textSubtle", "error", "warning", "success", "info"]
        texts.forEach(t => palette[t] = "#FFFFFF")
        return palette
    }
    function test_what_shows_on_the_page_reads_on_the_picture_data() {
        // Only cards hover in this colour, over a page they let through.
        const hoveredCards = { surface: "#00000000", surfaceRaised: "#00000000", surfaceInteractiveHover: "#FFFFFF66" }
        return [
            { tag: "a label on the page", strength: 0.51,
              top: { components: { navigation: { sections: { text: "#C0C0C0" } } } } },
            { tag: "a hovered label on a see-through surface", strength: 0.84,
              top: { components: { toolButton: { backgroundHover: "#FFFFFF66" } } } },
            { tag: "text on a see-through surface", strength: 0.84, palette: { surface: "#FFFFFF66" } },
            { tag: "an app's text on a see-through card", strength: 0.84,
              top: { components: { card: { background: "#FFFFFF66", text: "#000000", textSecondary: "#000000",
                                           textTertiary: "#000000" } } } },
            { tag: "an app's dim text on a see-through card", strength: 0.91, palette: { textSubtle: "#C8C8C8" },
              top: { components: { card: { background: "#FFFFFF66", text: "#000000", textSecondary: "#000000",
                                           textTertiary: "#000000" } } } },
            { tag: "a see-through page bar under a gradient", strength: 0.84,
              top: { gradients: { background: { type: "linear", angle: 0, stops: [[0, "#000000"], [1, "#101010"]] } },
                     components: { navigation: { pageBar: { background: "#FFFFFF66" } } } } },
            { tag: "primary", strength: 0.5, palette: { primary: "#808080" } },
            { tag: "a hovered card in a style left alone", strength: 0.84, palette: hoveredCards },
            { tag: "a hovered card in a style set otherwise", strength: 0.84, palette: hoveredCards,
              top: { components: { card: { tile: { border: "#FF0000" }, statCard: { border: "#FF0000" } } } } },
            { tag: "a see-through menu", strength: 0.57,
              top: { components: { menu: { background: "#FFFFFF33" } } } },
            { tag: "a hovered menu item, over the menu", strength: 0.75,
              top: { components: { menu: { background: "#FFFFFF33", backgroundHover: "#FFFFFF33" } } } },
        ]
    }
    function test_what_shows_on_the_page_reads_on_the_picture(data) {
        // Lighter and darker pixel by pixel: a layer is read over both.
        const picture = ThemeTestHelper.checkerUrl("png", 16, 16, 1, "#A0A0A0", "#808080")
        const alone = ThemeManager.install(shared(picture, { tint: "#000000" }, { palette: onGrey() }))
        verify(alone.ok, alone.errors.join("; "))
        const text = storedStrength()
        const r = ThemeManager.install(shared(picture, { tint: "#000000" },
                                              Object.assign({ palette: Object.assign(onGrey(), data.palette || {}) },
                                                            data.top || {})), "test.picture")
        verify(r.ok, r.errors.join("; "))
        verify(storedStrength() > text, storedStrength() + " over the page's " + text)
        compare(storedStrength(), data.strength)
    }

    // A label left alone in a style a theme sets counts as the page's text
    // in its colour: a segmented control's at 3:1, not the control's 4.5.
    function test_a_label_left_alone_in_a_style_set_counts_as_page_text() {
        const picture = ThemeTestHelper.checkerUrl("png", 16, 16, 1, "#A0A0A0", "#808080")
        const palette = Object.assign(onGrey(), { textSubtle: "#A0A0A0", surfaceRecessed: "#00000000" })
        const alone = ThemeManager.install(shared(picture, { tint: "#000000" }, { palette: palette }))
        verify(alone.ok, alone.errors.join("; "))
        const page = storedStrength()
        const r = ThemeManager.install(shared(picture, { tint: "#000000" }, {
            palette: palette, components: { segmented: { border: "#FF0000" } } }), "test.picture")
        verify(r.ok, r.errors.join("; "))
        compare([page, storedStrength()], [0.5, 0.5])
    }

    // A style left alone counts too: a selected row, 18% of a white
    // 'primary' over the picture, needs 0.46. Of a dark one, it darkens the
    // picture instead, and the page's text and a hover's grey set 0.27.
    function test_a_style_left_alone_counts_on_its_see_through_surfaces() {
        const picture = ThemeTestHelper.pictureUrl("png", 16, 16, "#A0A0A0", "#A0A0A0")
        const dark = ThemeManager.check(shared(picture, { tint: "#000000" },
                                               { palette: Object.assign(onGrey(), { primary: "#404040" }) }))
        verify(dark.ok, dark.errors.join("; "))
        const r = ThemeManager.install(shared(picture, { tint: "#000000" }, { palette: onGrey() }))
        verify(r.ok, r.errors.join("; "))
        compare([dark.warnings[0], storedStrength()], [
            "'pictures.background.tintStrength' raised from 0 to 0.27, so text reads on the picture", 0.46])
    }

    // Each of them must show on the tint, as the page's text must: white on
    // a half-white surface over a grey tint is 1.8:1 at any strength.
    function test_what_sits_on_a_surface_must_show_on_the_tint() {
        const r = ThemeManager.check(shared(grey(), { tint: "#808080" }, {
            palette: Object.assign(onGrey(), { surface: "#FFFFFF80" }) }))
        verify(!r.ok)
        verify(r.errors.indexOf("'palette.text' can't be seen on 'palette.surface' over 'pictures.background.tint' (1.8:1)") >= 0,
               r.errors.join("; "))
    }

    // Smooth scaling mixes neighbouring pixels: where black meets white, it
    // shows a grey that #767676 can't be read on, though it reads on both.
    // Each part is read with the pixels beside and below it.
    function test_colours_mixed_at_an_edge_are_read_data() {
        return [
            { tag: "side by side", picture: ThemeTestHelper.checkerUrl("png", 64, 32, 32, "#000000", "#FFFFFF") },
            { tag: "one above the other", picture: ThemeTestHelper.pictureUrl("png", 64, 64, "#000000", "#FFFFFF") },
        ]
    }
    function test_colours_mixed_at_an_edge_are_read(data) {
        const grey = "#767676"
        compare(contrastOf(grey, "#000000").toFixed(2), "4.62")
        compare(contrastOf(grey, "#FFFFFF").toFixed(2), "4.54")
        const palette = { background: "#000000", primary: grey }
        const texts = ["text", "textSecondary", "textTertiary", "textSubtle", "error", "warning", "success", "info"]
        texts.forEach(t => palette[t] = grey)
        const r = ThemeManager.install(shared(data.picture, { tint: "#000000" }, withoutLayers(palette)))
        verify(r.ok, r.errors.join("; "))
        compare(storedStrength(), 0.99)
        const white = ThemeTestHelper.tintedPixel("#FFFFFF", "#000000", storedStrength())
        const mixed = Qt.rgba(white.r / 2, white.g / 2, white.b / 2, 1)
        verify(contrastOf(grey, mixed) >= 4.5, contrastOf(grey, mixed))
    }

    // The raise comes first, and the list stays within 20.
    function test_the_raise_is_kept_within_the_cap() {
        const extra = {}
        for (let i = 0; i < 25; ++i)
            extra["k" + i] = i
        const r = ThemeManager.install(shared(ThemeTestHelper.pictureUrl("png", 16, 16, "#FFFFFF", "#FFFFFF"),
                                              { tint: "#000000" }, extra))
        verify(r.ok, r.errors.join("; "))
        compare(r.warnings.length, 20)
        verify(r.warnings[0].indexOf("'pictures.background.tintStrength' raised from 0 to") === 0, r.warnings[0])
        compare(r.warnings[19], "and 7 more")
    }

    // Without a tint of its own, the page's colour is laid over it.
    function test_the_page_colour_is_the_default_tint() {
        const white = ThemeTestHelper.pictureUrl("jpeg", 32, 32, "#FFFFFF", "#FFFFFF")
        const r = ThemeManager.install(shared(white, {}, { palette: { background: "#000000" } }))
        verify(r.ok, r.errors.join("; "))
        verify(r.warnings.join().indexOf("'pictures.background.tintStrength' raised from 0 to 0.78") === 0,
               r.warnings.join("; "))
    }

    // On the tint alone, the text must show.
    function test_text_must_show_on_the_tint() {
        const r = ThemeManager.check(shared(grey(), { tint: "#FFFFFF" }))
        verify(!r.ok)
        verify(r.errors.indexOf("'palette.text' can't be seen on 'pictures.background.tint' (1.0:1)") >= 0,
               r.errors.join("; "))
        // Installed, or by hand: loads, with a warning.
        const loaded = ThemeTestHelper.parse(JSON.stringify({ formatVersion: 1, id: "test.hand", name: "By hand",
            author: "tests", mode: "dark", pictures: { background: { image: "background.jpg", tint: "#FFFFFF" } } }))
        verify(loaded.ok, loaded.errors.join("; "))
        verify(loaded.warnings.join().indexOf("'palette.text' can't be seen on 'pictures.background.tint' (1.0:1)") >= 0,
               loaded.warnings.join("; "))
    }

    // ----- at load and when shown -----

    function handMade(image, extra) {
        const doc = { formatVersion: 1, id: "test.hand", name: "By hand", author: "tests", mode: "dark",
                      pictures: { background: Object.assign({ image: image }, extra || {}) } }
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed("test.hand/theme.json"), JSON.stringify(doc)))
    }

    // Load checks the picture as a file only: never decoded until shown.
    function test_load_checks_the_file_not_the_pixels() {
        handMade("background.jpg")
        ThemeTestHelper.startAgain()
        verify(findTheme("test.hand"))
        verify(!findTheme("test.hand").hasPicture, "missing")

        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed("test.hand/background.jpg"), "not a picture"))
        ThemeTestHelper.startAgain()
        verify(findTheme("test.hand").hasPicture, "not decoded at load")
        verify(!ThemeTestHelper.providerImage(ThemeManager.pictureOf("test.hand"), 10, 10).ok, "refused when shown")

        verify(ThemeTestHelper.removeFile(ThemeTestHelper.installed("test.hand/background.jpg")))
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed("test.hand/background.jpg/inside"), "x"))
        ThemeTestHelper.startAgain()
        verify(!findTheme("test.hand").hasPicture, "a folder")

        ThemeTestHelper.clearInstalled()
        handMade("other.png")
        ThemeTestHelper.startAgain()
        verify(findTheme("test.hand") && !findTheme("test.hand").hasPicture, "another name")
        verify(ThemeTestHelper.parse(ThemeTestHelper.readFile(ThemeTestHelper.installed("test.hand/theme.json")))
               .warnings.join().indexOf("'pictures.background.image' must be \"background.jpg\"; ignored") >= 0)

        ThemeTestHelper.clearInstalled()
        handMade("background.jpg", { sha256: "ABC" })
        verify(ThemeTestHelper.writePicture(ThemeTestHelper.installed("test.hand/background.jpg"), grey()))
        ThemeTestHelper.startAgain()
        verify(findTheme("test.hand") && !findTheme("test.hand").hasPicture, "a bad sha256")
        verify(ThemeTestHelper.parse(ThemeTestHelper.readFile(ThemeTestHelper.installed("test.hand/theme.json")))
               .warnings.join().indexOf("'pictures.background.sha256' must be 64 hex digits; ignored") >= 0)

        ThemeTestHelper.clearInstalled()
        handMade("background.jpg")
        verify(ThemeTestHelper.writeFile(ThemeTestHelper.installed("test.hand/background.jpg"),
                                         "x".repeat(8 * 1024 * 1024 + 1)))
        ThemeTestHelper.startAgain()
        verify(!findTheme("test.hand").hasPicture, "larger than 8 MiB")
    }

    function test_load_refuses_linked_or_waiting_pictures() {
        handMade("background.jpg")
        const target = ThemeTestHelper.outside("target.jpg")
        verify(ThemeTestHelper.writeFile(target, "x"))
        if (ThemeTestHelper.makeLink(ThemeTestHelper.installed("test.hand/background.jpg"), target)) {
            ThemeTestHelper.startAgain()
            verify(!findTheme("test.hand").hasPicture, "a link")
            verify(ThemeTestHelper.removeFile(ThemeTestHelper.installed("test.hand/background.jpg")))
        }
        if (!ThemeTestHelper.makeFifo(ThemeTestHelper.installed("test.hand/background.jpg")))
            skip("no FIFOs here")
        ThemeTestHelper.startAgain()
        verify(!findTheme("test.hand").hasPicture, "a FIFO")
    }

    // The host's provider reads the file again: tinted, scaled down to cover
    // the size asked for, never up; refused if it changed since install.
    function test_the_provider_checks_again() {
        const r = ThemeManager.install(shared(grey(), { tint: "#400000", tintStrength: 0.5 }))
        verify(r.ok, r.errors.join("; "))
        compare(r.warnings, [])
        const url = ThemeManager.pictureOf("test.picture")
        let p = ThemeTestHelper.providerImage(url, 32, 16)
        verify(p.ok)
        compare(p.width, 32)
        compare(p.height, 24)
        near(p.top, Qt.rgba((0x30 * 0.5 + 0x40 * 0.5) / 255, 0x30 * 0.5 / 255, 0x30 * 0.5 / 255, 1), "tinted")
        p = ThemeTestHelper.providerImage(url, 1000, 1000)
        compare(p.width, 64)
        compare(p.height, 48)
        compare(ThemeTestHelper.providerImage(String(url).replace("test.picture", "test.other"), 10, 10).ok, false)
        compare(ThemeTestHelper.providerImage(String(url).replace("test.picture", ".."), 10, 10).ok, false)

        // Another good picture in its place: refused by its hash alone.
        const another = ThemeTestHelper.pictureUrl("jpeg", 64, 48, "#505050", "#404040")
        verify(ThemeTestHelper.writePicture(installed("background.jpg"), another))
        compare(ThemeTestHelper.providerImage(url, 10, 10).ok, false, "changed since install")
        handMade("background.jpg")
        verify(ThemeTestHelper.writePicture(ThemeTestHelper.installed("test.hand/background.jpg"), another))
        ThemeTestHelper.startAgain()
        verify(ThemeTestHelper.providerImage(ThemeManager.pictureOf("test.hand"), 10, 10).ok, "no hash, by hand")
    }

    // Linked in after load, even to the same bytes: not followed.
    function test_the_provider_doesnt_follow_a_link() {
        verify(ThemeManager.install(shared(grey())).ok)
        const url = ThemeManager.pictureOf("test.picture")
        verify(ThemeTestHelper.providerImage(url, 10, 10).ok)
        const copy = ThemeTestHelper.outside("same.jpg")
        verify(ThemeTestHelper.copyFile(installed("background.jpg"), copy))
        verify(ThemeTestHelper.removeFile(installed("background.jpg")))
        if (!ThemeTestHelper.makeLink(installed("background.jpg"), copy))
            skip("no file links here")
        // The size read before is the copy checked then; a new read isn't
        // made through the link.
        verify(ThemeTestHelper.providerImage(url, 10, 10).ok, "kept as checked")
        compare(ThemeTestHelper.providerImage(url, 12, 12).ok, false)
    }

    // Every view asking for one size shares one image, read once, so it is
    // in memory once. Another size, or the theme shown again after another,
    // is read again.
    function test_views_share_one_picture() {
        verify(ThemeManager.install(shared(grey())).ok)
        verify(ThemeManager.select("test.picture"))
        const url = ThemeManager.pictureOf("test.picture")
        const a = ThemeTestHelper.providerImage(url, 32, 16)
        verify(a.ok)
        compare(ThemeTestHelper.providerImage(url, 32, 16).cacheKey, a.cacheKey, "one copy")
        verify(ThemeTestHelper.providerImage(url, 64, 48).cacheKey !== a.cacheKey, "another size")
        verify(ThemeManager.select("dark"))
        verify(ThemeManager.select("test.picture"))
        verify(ThemeTestHelper.providerImage(url, 32, 16).cacheKey !== a.cacheKey, "another theme shown meanwhile")
        compare(ThemeTestHelper.distinctImagesAtOnce(url, 20, 10, 6), 1, "asked at once: one read")
        ThemeManager.select("dark")
    }

    // Another theme shown while a request was on its way: what it read is
    // given, not kept.
    function test_a_picture_read_across_a_switch_isnt_kept() {
        verify(ThemeManager.install(shared(grey())).ok)
        verify(ThemeManager.select("test.picture"))
        const url = ThemeManager.pictureOf("test.picture")
        const a = ThemeTestHelper.providerImageAcrossASwitch(url, 32, 16)
        verify(a.ok, "given")
        verify(ThemeTestHelper.providerImage(url, 32, 16).cacheKey !== a.cacheKey, "not kept")
        ThemeManager.select("dark")
    }

    // The two sizes last asked for are kept, not the first two.
    function test_the_sizes_last_asked_for_are_kept() {
        verify(ThemeManager.install(shared(grey())).ok)
        verify(ThemeManager.select("test.picture"))
        const url = ThemeManager.pictureOf("test.picture")
        const a = ThemeTestHelper.providerImage(url, 32, 16).cacheKey
        const b = ThemeTestHelper.providerImage(url, 64, 48).cacheKey
        compare(ThemeTestHelper.providerImage(url, 32, 16).cacheKey, a)
        ThemeTestHelper.providerImage(url, 16, 8)
        compare(ThemeTestHelper.providerImage(url, 32, 16).cacheKey, a, "asked for since")
        verify(ThemeTestHelper.providerImage(url, 64, 48).cacheKey !== b, "the oldest went")
        ThemeManager.select("dark")
    }

    // A photo by hand, taken sideways: scaled upright to cover the size asked.
    function test_the_provider_turns_a_photo_before_scaling() {
        handMade("background.jpg")
        verify(ThemeTestHelper.writePicture(ThemeTestHelper.installed("test.hand/background.jpg"),
                                            ThemeTestHelper.orientedJpegUrl(64, 32, 6)))
        ThemeTestHelper.startAgain()
        const p = ThemeTestHelper.providerImage(ThemeManager.pictureOf("test.hand"), 16, 8)
        verify(p.ok)
        compare(p.width, 16)
        compare(p.height, 32)
    }

    // A tint edited in that text can't be seen on is dropped at load: the
    // page's colour is laid over the picture instead.
    function test_an_unseen_tint_is_dropped_at_load() {
        handMade("background.jpg", { tint: "#FFFFFF", tintStrength: 0 })
        verify(ThemeTestHelper.writePicture(ThemeTestHelper.installed("test.hand/background.jpg"),
                                            ThemeTestHelper.pictureUrl("jpeg", 32, 32, "#FFFFFF", "#FFFFFF")))
        ThemeTestHelper.startAgain()
        const p = ThemeTestHelper.providerImage(ThemeManager.pictureOf("test.hand"), 32, 32)
        verify(p.ok)
        verify(p.top.r < 0.3, "white under Dark's page colour: " + p.top)
    }

    // Stored within 8 MiB: at a lower quality where it must, else refused.
    function test_the_stored_picture_fits() {
        const noise = ThemeTestHelper.noiseUrl(128, 128)
        const full = ThemeTestHelper.storedSize(noise, 1 << 30)
        verify(full > 0)
        const smaller = ThemeTestHelper.storedSize(noise, full - 1)
        verify(smaller > 0 && smaller < full, smaller + " of " + full)
        compare(ThemeTestHelper.storedSize(noise, 100), 0)
    }

    // The provider reads the styles too.
    function test_the_provider_raises_a_tint_for_the_styles() {
        const picture = ThemeTestHelper.pictureUrl("png", 16, 16, "#A0A0A0", "#A0A0A0")
        verify(ThemeManager.install(shared(picture, { tint: "#000000" }, {
            palette: onGrey(), components: { navigation: { sections: { text: "#C0C0C0" } } } })).ok)
        const strength = storedStrength()
        const path = installed("theme.json")
        const doc = JSON.parse(ThemeTestHelper.readFile(path))
        doc.pictures.background.tintStrength = 0
        verify(ThemeTestHelper.writeFile(path, JSON.stringify(doc)))
        ThemeTestHelper.startAgain()
        const p = ThemeTestHelper.providerImage(ThemeManager.pictureOf("test.picture"), 16, 16)
        verify(p.ok)
        near(p.top, ThemeTestHelper.tintedPixel("#A0A0A0", "#000000", strength), "as installed")
    }

    // A picture swapped in by hand at the same size and time gets a new URL.
    function test_a_picture_replaced_by_hand_gets_a_new_url() {
        handMade("background.jpg")
        const path = ThemeTestHelper.installed("test.hand/background.jpg")
        verify(ThemeTestHelper.writePicture(path, ThemeTestHelper.pictureUrl("jpeg", 32, 32, "#101010", "#101010"), 4096))
        ThemeTestHelper.startAgain()
        const first = String(ThemeManager.pictureOf("test.hand"))
        verify(ThemeTestHelper.replaceKeepingSizeAndTime(
                   path, ThemeTestHelper.pictureUrl("jpeg", 32, 32, "#181818", "#181818")))
        compare(ThemeTestHelper.providerImage(first, 32, 32).ok, false, "changed since themes were read")
        ThemeTestHelper.startAgain()
        const second = String(ThemeManager.pictureOf("test.hand"))
        verify(second !== first, second)
        near(ThemeTestHelper.providerImage(second, 32, 32).top, "#181818")
    }

    // Qt asks for the picture's own size, turned upright, not the size it got.
    function test_the_provider_gives_the_pictures_own_size() {
        handMade("background.jpg")
        verify(ThemeTestHelper.writePicture(ThemeTestHelper.installed("test.hand/background.jpg"),
                                            ThemeTestHelper.orientedJpegUrl(64, 32, 6)))
        ThemeTestHelper.startAgain()
        const p = ThemeTestHelper.providerImage(ThemeManager.pictureOf("test.hand"), 16, 8)
        verify(p.ok)
        compare([p.width, p.height], [16, 32])
        compare([p.sourceWidth, p.sourceHeight], [32, 64])
    }

    // A hand-edited file can't lower the tint below what the text needs.
    function test_the_provider_raises_a_lowered_tint() {
        const half = ThemeTestHelper.pictureUrl("png", 64, 64, "#FFFFFF", "#000000")
        verify(ThemeManager.install(shared(half, { tint: "#000000" })).ok)
        const path = installed("theme.json")
        const doc = JSON.parse(ThemeTestHelper.readFile(path))
        doc.pictures.background.tintStrength = 0
        verify(ThemeTestHelper.writeFile(path, JSON.stringify(doc)))
        ThemeTestHelper.startAgain()
        const p = ThemeTestHelper.providerImage(ThemeManager.pictureOf("test.picture"), 64, 64)
        verify(p.ok)
        near(p.top, Qt.rgba(56 / 255, 56 / 255, 56 / 255, 1), "white under black at 0.78")
    }

    // ----- startCheck: check() off the GUI thread -----

    SignalSpy { id: checkedSpy; target: ThemeManager; signalName: "checked" }

    function checkedLater(url) {
        checkedSpy.clear()
        ThemeManager.startCheck(url)
        compare(checkedSpy.count, 0, "answered later, not in the call")
        checkedSpy.wait(15000)
        compare(checkedSpy.count, 1)
        compare(String(checkedSpy.signalArguments[0][0]), String(url))
        return checkedSpy.signalArguments[0][1]
    }

    // The same answer as check()'s, every key.
    function test_a_check_in_the_background_answers_as_check() {
        const url = shared(grey())
        const later = checkedLater(url)
        const now = ThemeManager.check(url)
        compare(Object.keys(later).sort(), Object.keys(now).sort())
        const keys = Object.keys(now)
        for (let i = 0; i < keys.length; ++i)
            compare(later[keys[i]], now[keys[i]], keys[i])
        verify(later.ok, later.errors.join("; "))
        compare(later.id, "test.picture")
    }

    // install() of the file checked, at its size and time still, writes what
    // the check read: once. Changed, it is read again.
    function test_install_writes_what_was_checked() {
        const url = shared(grey())
        const path = ThemeTestHelper.urlPath(url)
        verify(checkedLater(url).ok)
        // The same size and time, other bytes: only a file not read again
        // installs the name checked.
        const time = ThemeTestHelper.modified(path)
        shared(grey(), {}, { name: "Pictura" })
        verify(ThemeTestHelper.setModified(path, time))
        let r = ThemeManager.install(url)
        verify(r.ok, r.errors.join("; "))
        compare(findTheme("test.picture").name, "Picture")
        verify(ThemeTestHelper.imageInfo(installed("background.jpg")).ok)
        r = ThemeManager.install(url, "test.picture")
        verify(r.ok, r.errors.join("; "))
        compare(findTheme("test.picture").name, "Pictura", "the check is used once")

        verify(checkedLater(url).ok)
        shared(grey(), {}, { name: "Changed since" })
        r = ThemeManager.install(url, "test.picture")
        verify(r.ok, r.errors.join("; "))
        compare(findTheme("test.picture").name, "Changed since", "a file changed is read again")
    }

    // Refused as already installed, the check is kept for the install that
    // replaces it.
    function test_a_check_outlives_an_install_refused_as_already_installed() {
        const url = shared(grey())
        const path = ThemeTestHelper.urlPath(url)
        verify(ThemeManager.install(url).ok)
        verify(checkedLater(url).ok)
        const time = ThemeTestHelper.modified(path)
        shared(grey(), {}, { name: "Pictura" })
        verify(ThemeTestHelper.setModified(path, time))
        let r = ThemeManager.install(url)
        verify(!r.ok)
        compare(r.errors, ["\u201cPicture\u201d is already installed."])
        r = ThemeManager.install(url, "test.picture")
        verify(r.ok, r.errors.join("; "))
        compare(findTheme("test.picture").name, "Picture", "what was checked")
    }

    // Asked again before the answer: only the last is answered.
    function test_a_later_check_drops_the_earlier_ones() {
        const first = shared(grey())
        const path = ThemeTestHelper.outside("second.theme.json")
        verify(ThemeTestHelper.writeFile(path, JSON.stringify({ formatVersion: 1, id: "test.second", name: "Second",
                                                                 author: "tests", mode: "dark" })))
        const second = ThemeTestHelper.url(path)
        checkedSpy.clear()
        ThemeManager.startCheck(first)
        ThemeManager.startCheck(first)
        ThemeManager.startCheck(second)
        checkedSpy.wait(15000)
        wait(200)
        compare(checkedSpy.count, 1)
        compare(String(checkedSpy.signalArguments[0][0]), String(second))
        compare(checkedSpy.signalArguments[0][1].id, "test.second")

        // The first already being read, a picture that takes a while: its
        // answer is dropped when it comes.
        const slow = shared(ThemeTestHelper.pictureUrl("jpeg", 3840, 3840, "#303030", "#202020"))
        checkedSpy.clear()
        ThemeManager.startCheck(slow)
        wait(20)
        ThemeManager.startCheck(second)
        checkedSpy.wait(15000)
        wait(500)
        compare(checkedSpy.count, 1)
        compare(String(checkedSpy.signalArguments[0][0]), String(second))
    }

    // What only the store knows is asked on the GUI thread: an id another
    // directory provides is refused.
    function test_a_check_in_the_background_sees_the_store() {
        const r = checkedLater(shared(grey(), {}, { id: "test.bundled" }))
        verify(!r.ok)
        compare(r.errors, ["Another theme folder already provides the id \u201ctest.bundled\u201d."])
    }
}
