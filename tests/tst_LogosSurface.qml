import QtQuick
import QtQuick.Shapes
import QtTest

import Logos.Theme
import Logos.Controls
import LogosTests

TestCase {
    id: root
    name: "LogosSurface"
    width: 400
    height: 400
    visible: true
    when: windowShown

    // test.gradient (tests/fixtures/themes): background runs #201848 → #000000
    // top to bottom, primary #FFB36B → #FF5E8A left to right.
    readonly property color backgroundTop: "#201848"
    readonly property color primaryLeft: "#FFB36B"
    readonly property color primaryRight: "#FF5E8A"

    Component {
        id: surface
        LogosSurface {}
    }
    Component {
        id: holder
        Item { anchors.fill: parent }
    }
    Component {
        id: whiteBox
        Rectangle { anchors.fill: parent; color: "white" }
    }

    function init() {
        compare(Theme._backgroundPages, 0, "a page from an earlier test is still counted")
    }
    function cleanup() {
        ThemeManager.select("dark")
        Theme.windowOffset = Qt.point(0, 0)
        Theme.windowSize = Qt.size(0, 0)
    }

    function make(props, parent) {
        return createTemporaryObject(surface, parent || root, props)
    }
    // The background gradient's colour `t` of the way down.
    function backgroundAt(t) {
        return Qt.rgba(backgroundTop.r * (1 - t), backgroundTop.g * (1 - t), backgroundTop.b * (1 - t), 1)
    }
    function primaryAt(t) {
        return Qt.tint(primaryLeft, Qt.rgba(primaryRight.r, primaryRight.g, primaryRight.b, t))
    }
    function near(actual, expected, what) {
        const tolerance = 3 / 255
        verify(Math.abs(actual.r - expected.r) <= tolerance && Math.abs(actual.g - expected.g) <= tolerance
               && Math.abs(actual.b - expected.b) <= tolerance,
               (what || "") + ": " + actual + " is not " + expected)
    }
    // grabImage renders the window first.
    function pixel(x, y) {
        return grabImage(root).pixel(x, y)
    }

    // Under a theme without gradients it is the Rectangle it replaces.
    function test_without_gradient_it_is_a_rectangle() {
        const s = make({ slot: "primary", color: "#336699", x: 10, y: 10, width: 100, height: 40, radius: 4 })
        verify(!s.hasGradient)
        verify(s.fillItem.visible)
        verify(!s.gradientItem.active)
        compare(s.fillItem.color, Qt.color("#336699"))
        compare(s.fillItem.radius, 4)
        near(pixel(60, 30), Qt.color("#336699"))
    }

    function test_primary_gradient_spans_the_item() {
        verify(ThemeManager.select("test.gradient"))
        const s = make({ slot: "primary", color: "red", x: 0, y: 0, width: 200, height: 40 })
        verify(s.hasGradient)
        verify(!s.fillItem.visible)
        verify(s.gradientItem.active)
        near(pixel(0, 20), primaryLeft, "left")
        near(pixel(199, 20), primaryRight, "right")
        // Moving it moves the gradient with it.
        s.x = 150
        near(pixel(150, 20), primaryLeft, "moved")
    }

    // Square corners have hard edges, as a Rectangle's. The curve renderer's
    // antialiasing let what is under a surface show along each edge: round a
    // page, a line of its view's backing. The pixels show it at a pixel ratio
    // of 2 on a GPU (here Xvfb with Mesa), not on the software renderer.
    function test_square_corners_have_hard_edges() {
        verify(ThemeManager.select("test.gradient"))
        const white = createTemporaryObject(whiteBox, root)
        const s = make({ slot: "background", color: Theme.palette.background,
                         x: 100, y: 100, width: 200, height: 200 }, white)
        compare(s.gradientItem.item.preferredRendererType, Shape.GeometryRenderer)
        const image = grabImage(root)
        const ratio = image.width / root.width
        near(image.pixel(200 * ratio, 100 * ratio), backgroundAt(0.25), "top edge")
        near(image.pixel(100 * ratio, 200 * ratio), backgroundAt(0.5), "left edge")
        near(image.pixel(300 * ratio - 1, 200 * ratio), backgroundAt(0.5), "right edge")
        near(image.pixel(200 * ratio, 300 * ratio - 1), backgroundAt(0.75), "bottom edge")
        s.radius = 8
        compare(s.gradientItem.item.preferredRendererType, Shape.CurveRenderer, "rounded corners prefer the curve renderer")
    }

    function test_no_slot_is_its_colour() {
        verify(ThemeManager.select("test.gradient"))
        const s = make({ color: "#336699", width: 100, height: 40 })
        verify(!s.hasGradient)
        near(pixel(50, 20), Qt.color("#336699"))
    }

    // A slot the theme has no gradient for draws `color`.
    function test_slot_without_gradient_is_its_colour() {
        verify(ThemeManager.select("test.partial"))
        const s = make({ slot: "background", color: "#336699", width: 100, height: 40 })
        verify(!s.hasGradient)
        compare(Theme._backgroundPages, 1)
        near(pixel(50, 20), Qt.color("#336699"))
    }

    // The background spans the window, so a part in a different place lines
    // up with the page around it.
    function test_background_spans_the_window() {
        verify(ThemeManager.select("test.gradient"))
        const page = make({ slot: "background", width: 200, height: 400 })
        const bar = make({ slot: "background", followsPage: true, x: 200, y: 300, width: 200, height: 50 })
        verify(page.hasGradient)
        verify(bar.hasGradient)
        near(pixel(100, 0), backgroundTop, "page top")
        near(pixel(300, 325), pixel(100, 325), "bar continues the page")
        near(pixel(300, 325), backgroundAt(325 / 400), "bar")
    }

    // A page that keeps its solid colour keeps solid bars.
    function test_follower_is_solid_without_a_page() {
        verify(ThemeManager.select("test.gradient"))
        const bar = make({ slot: "background", followsPage: true, color: "#336699", width: 200, height: 50 })
        verify(!bar.hasGradient)
        compare(Theme._backgroundPages, 0)
        near(pixel(100, 25), Qt.color("#336699"))

        const page = make({ slot: "background", width: 400, height: 400, z: -1 })
        verify(bar.hasGradient)
        page.visible = false
        compare(Theme._backgroundPages, 0)
        verify(!bar.hasGradient)
        page.visible = true
        verify(bar.hasGradient)
        page.destroy()
        tryCompare(Theme, "_backgroundPages", 0)
        verify(!bar.hasGradient)
    }

    // Any ancestor moving, as a page sliding in, keeps it lined up.
    function test_gradient_follows_its_place_in_the_window() {
        verify(ThemeManager.select("test.gradient"))
        const box = createTemporaryObject(holder, root)
        const inner = createTemporaryObject(holder, box)
        const page = make({ slot: "background", width: 400, height: 100 }, inner)
        near(pixel(200, 0), backgroundTop, "at the top")
        box.anchors.fill = undefined
        box.y = 200
        near(pixel(200, 200), backgroundAt(0.5), "moved down")
        // Reparented: it follows its new ancestors.
        const other = createTemporaryObject(holder, root)
        other.anchors.fill = undefined
        other.y = 100
        page.parent = other
        near(pixel(200, 100), backgroundAt(0.25), "reparented")
        box.y = 0
        near(pixel(200, 100), backgroundAt(0.25), "old ancestor moved")
    }

    // A scaled ancestor, as a popup growing in, keeps it lined up.
    function test_gradient_follows_a_scaled_ancestor() {
        verify(ThemeManager.select("test.gradient"))
        const box = createTemporaryObject(holder, root)
        make({ slot: "background", width: 400, height: 400 }, box)
        box.scale = 0.5
        near(pixel(200, 120), backgroundAt(0.3), "near the top")
        near(pixel(200, 280), backgroundAt(0.7), "near the bottom")
    }

    // A scaled ancestor that resizes moves what it holds, about its centre.
    function test_gradient_follows_a_scaled_ancestor_resizing() {
        verify(ThemeManager.select("test.gradient"))
        const box = createTemporaryObject(holder, root)
        box.anchors.fill = undefined
        box.width = 400
        box.height = 400
        box.scale = 0.5
        const page = make({ slot: "background" }, box)
        page.anchors.fill = box
        near(pixel(200, 120), backgroundAt(0.3), "scaled")
        box.height = 600
        near(pixel(200, 200), backgroundAt(0.5), "resized")
        near(pixel(200, 300), backgroundAt(0.75), "resized, lower")
    }

    // A translucent gradient shows the slot's palette colour beneath it, which
    // the theme's contrast check counts on: not what is behind the surface,
    // nor the surface's own `color`.
    function test_translucent_gradient_is_drawn_over_the_slot_colour() {
        verify(ThemeManager.select("test.translucent"))
        const white = createTemporaryObject(whiteBox, root)
        const page = make({ slot: "background", color: "white", width: 200, height: 400 }, white)
        make({ slot: "primary", color: "orange", x: 250, width: 100, height: 40 }, white)
        verify(page.hasGradient)
        verify(!page.fillItem.visible)
        near(pixel(100, 0), Qt.color("black"), "page top: clear over black")
        near(pixel(250, 20), Qt.rgba(128 / 255, 0, 127 / 255, 1), "half red over blue")
    }

    // QML and a C++ host painting with brush() draw the same colours, at the
    // stops and between them, whatever is under each: white here, green in
    // the C++ helper.
    function test_translucent_gradient_matches_the_cpp_brush() {
        verify(ThemeManager.select("test.translucent"))
        const white = createTemporaryObject(whiteBox, root)
        make({ slot: "background", color: Theme.palette.background, width: 400, height: 400 }, white)
        make({ slot: "primary", color: Theme.palette.primary, y: 100, width: 200, height: 40 }, white)
        for (const y of [1, 200, 398])
            near(pixel(300, y), ThemeTestHelper.storeBrushPixel("background", 400, 400, 300, y), "background at " + y)
        for (const x of [1, 100, 198])
            near(pixel(x, 120), ThemeTestHelper.storeBrushPixel("primary", 200, 40, x, 20), "primary at " + x)
    }

    // A radial gradient off centre: QML draws what C++'s brush() describes.
    function test_radial_gradient_matches_the_cpp_brush() {
        verify(ThemeManager.select("test.radial"))
        make({ slot: "background", width: 400, height: 400 })
        const b = ThemeTestHelper.storeBrush("background", 0, 0, 400, 400)
        compare(b.type, "radial")
        compare(b.center, Qt.point(100, 200))
        compare(b.radius, 200)
        near(pixel(100, 200), Qt.color("#FF0000"), "centre")
        near(pixel(200, 200), Qt.rgba(0.5, 0, 0.5, 1), "half way")
        near(pixel(100, 300), pixel(200, 200), "half way, downwards")
        near(pixel(302, 200), Qt.color("#0000FF"), "past the edge")
    }

    // A host building one window from several views says where this one is.
    function test_place_view_shifts_the_gradient() {
        verify(ThemeManager.select("test.gradient"))
        make({ slot: "background", width: 400, height: 400 })
        ThemeTestHelper.placeView(root, 0, 400, 400, 800)
        compare(Theme.windowOffset, Qt.point(0, 400))
        compare(Theme.windowSize, Qt.size(400, 800))
        near(pixel(200, 0), backgroundAt(0.5), "the view's top is the window's middle")
        near(pixel(200, 200), backgroundAt(0.75))
    }

    function test_state_layer_lies_over_the_gradient() {
        verify(ThemeManager.select("test.gradient"))
        const s = make({ slot: "primary", width: 200, height: 40 })
        const before = pixel(100, 20)
        s.stateLayer = "#80000000"
        const after = pixel(100, 20)
        near(after, Qt.rgba(before.r / 2, before.g / 2, before.b / 2, 1), "half black over it")
        s.stateLayer = "transparent"
        near(pixel(100, 20), before, "gone")
    }

    // Hover and press tint inside the border, which keeps its colour.
    function test_state_layer_keeps_the_border() {
        verify(ThemeManager.select("test.gradient"))
        const s = make({ slot: "primary", width: 200, height: 40 })
        s.border.width = 4
        s.border.color = "#00FF00"
        const before = pixel(100, 20)
        s.stateLayer = "#80000000"
        near(pixel(100, 1), Qt.color("#00FF00"), "border")
        const after = pixel(100, 20)
        near(after, Qt.rgba(before.r / 2, before.g / 2, before.b / 2, 1), "inside")
    }

    function test_border_and_radius_on_the_gradient() {
        verify(ThemeManager.select("test.gradient"))
        const s = make({ slot: "primary", width: 200, height: 40, radius: 20 })
        s.border.width = 4
        s.border.color = "#00FF00"
        near(pixel(100, 1), Qt.color("#00FF00"), "border")
        near(pixel(1, 1), pixel(300, 300), "outside the rounded corner")
        near(pixel(10, 20), primaryAt(10 / 200), "inside")
    }

    // A border fills square corners, as a Rectangle's does: Qt's default
    // bevel join cut each one off.
    function test_border_fills_square_corners() {
        verify(ThemeManager.select("test.gradient"))
        const s = make({ slot: "primary", x: 100, y: 100, width: 200, height: 40 })
        s.border.width = 4
        s.border.color = "#00FF00"
        const image = grabImage(root)
        const ratio = image.width / root.width
        const left = 100 * ratio, right = 300 * ratio - 1, top = 100 * ratio, bottom = 140 * ratio - 1
        near(image.pixel(left, top), Qt.color("#00FF00"), "top left")
        near(image.pixel(right, top), Qt.color("#00FF00"), "top right")
        near(image.pixel(left, bottom), Qt.color("#00FF00"), "bottom left")
        near(image.pixel(right, bottom), Qt.color("#00FF00"), "bottom right")
    }

    // ----- picture -----
    // 40 × 40: red over its top half, blue below; over the 400 × 400 window
    // it covers, the top half red.
    readonly property color pictureTop: "#C00000"
    readonly property color pictureBottom: "#0000C0"
    function picture() {
        return ThemeTestHelper.pictureUrl("png", 40, 40, pictureTop, pictureBottom)
    }
    function shown(s) {
        tryCompare(s.pictureItem, "status", Image.Ready)
        return s
    }

    // Nothing is made for a picture until there is one.
    function test_no_picture_by_default() {
        const s = make({ slot: "background", color: "#336699", width: 400, height: 400 })
        compare(s.pictureItem, null)
        near(pixel(200, 200), Qt.color("#336699"))
        s.picture = picture()
        shown(s)
        s.picture = ""
        compare(s.pictureItem, null, "gone with it")
    }

    // A background picture spans the window, so each part shows its own piece.
    function test_background_picture_spans_the_window() {
        const top = shown(make({ slot: "background", picture: picture(), width: 400, height: 100 }))
        const bottom = shown(make({ slot: "background", picture: picture(), y: 300, width: 400, height: 100 }))
        near(pixel(200, 50), pictureTop, "top part")
        near(pixel(200, 350), pictureBottom, "bottom part")
        compare(bottom.pictureItem.fillMode, Image.PreserveAspectCrop)
    }

    // On any other slot it spans the item.
    function test_picture_spans_the_item_elsewhere() {
        shown(make({ slot: "primary", picture: picture(), y: 300, width: 400, height: 100 }))
        near(pixel(200, 310), pictureTop, "item's top")
        near(pixel(200, 390), pictureBottom, "item's bottom")
    }

    // Cropped to cover, never stretched: a wide item shows the middle rows.
    function test_picture_is_cropped_not_stretched() {
        const s = shown(make({ picture: ThemeTestHelper.checkerUrl("png", 40, 40, 20, "#C00000", "#0000C0"),
                               width: 400, height: 100 }))
        // Scaled to 400 × 400, rows 150–250 shown: 20 px squares become 200.
        near(pixel(100, 10), Qt.color("#C00000"), "upper left square, lower part")
        near(pixel(100, 90), Qt.color("#0000C0"), "lower left square, upper part")
        near(pixel(300, 10), Qt.color("#0000C0"), "upper right square")
    }

    // Over the fill and the gradient both.
    function test_picture_lies_over_the_gradient() {
        verify(ThemeManager.select("test.gradient"))
        const s = shown(make({ slot: "background", picture: picture(), width: 400, height: 400 }))
        verify(s.hasGradient)
        near(pixel(200, 0), pictureTop)
        s.picture = ""
        near(pixel(200, 0), backgroundTop, "the gradient again")
    }

    // A page sliding in keeps its piece of the picture, gradient or not.
    function test_picture_follows_its_place_in_the_window() {
        const box = createTemporaryObject(holder, root)
        const s = shown(make({ slot: "background", picture: picture(), width: 400, height: 100 }, box))
        verify(!s.hasGradient)
        near(pixel(200, 50), pictureTop, "at the top")
        box.anchors.fill = undefined
        box.y = 300
        near(pixel(200, 350), pictureBottom, "moved down")
    }

    // A host building one window from several views says where this one is.
    function test_place_view_shifts_the_picture() {
        shown(make({ slot: "background", picture: picture(), width: 400, height: 400 }))
        ThemeTestHelper.placeView(root, 0, 400, 400, 800)
        // 40 × 40 over 400 × 800: 800 × 800, the window's lower half blue.
        near(pixel(200, 10), pictureBottom, "the view is the window's lower half")
    }

    function test_border_on_the_picture() {
        const s = shown(make({ picture: picture(), width: 200, height: 40 }))
        s.border.width = 4
        s.border.color = "#00FF00"
        near(pixel(100, 1), Qt.color("#00FF00"), "border")
        near(pixel(100, 3), Qt.color("#00FF00"), "the picture stays inside it")
        near(pixel(100, 10), pictureTop, "inside")
        near(pixel(100, 30), pictureBottom, "inside, lower")
    }

    // Rounded corners are a MultiEffect mask, which an offscreen run (Qt
    // Quick's software renderer) doesn't draw, so only that it is set up is
    // checked here, as on a GPU.
    function test_rounded_picture_is_masked() {
        const s = shown(make({ picture: picture(), width: 200, height: 40, _masks: true }))
        const frame = s.pictureItem.parent
        verify(!frame.layer.enabled, "square: drawn as it is")
        s.radius = 20
        verify(frame.layer.enabled, "rounded")
        const mask = Array.from(frame.parent.children).find(c => c !== frame && c.anchors.fill === frame)
        verify(mask.layer.enabled)
        compare(mask.layer.samples, 4, "smooth corners, as LogosArtwork's")
        s.border.width = 20
        verify(!frame.layer.enabled, "the border takes the whole corner")
    }

    // Without a mask to round it, a rounded surface shows its gradient and
    // state layer, not a picture vanished with them; a square one shows it.
    function test_rounded_picture_without_a_mask_shows_the_gradient() {
        verify(ThemeManager.select("test.gradient"))
        const s = make({ slot: "primary", picture: picture(), width: 200, height: 40, radius: 10 })
        if (s.GraphicsInfo.api !== GraphicsInfo.Software)
            skip("drawn on a GPU here")
        verify(!s._masks)
        compare(s.pictureItem, null)
        near(pixel(100, 20), primaryAt(0.5), "the gradient")
        s.stateLayer = "#80000000"
        const p = primaryAt(0.5)
        near(pixel(100, 20), Qt.rgba(p.r / 2, p.g / 2, p.b / 2, 1), "its state layer")
        s.radius = 0
        shown(s)
        near(pixel(100, 5), Qt.rgba(pictureTop.r / 2, pictureTop.g / 2, pictureTop.b / 2, 1), "square: the picture")
    }

    // On a plain fill, a picture not shown still gets its state layer; a
    // fill without a picture changes its colour instead, as before.
    function test_state_layer_on_the_fill_without_the_picture() {
        const s = make({ color: "#C0C0C0", picture: picture(), width: 200, height: 40, radius: 10,
                         _masks: false })
        compare(s.pictureItem, null)
        near(pixel(100, 20), Qt.color("#C0C0C0"))
        s.stateLayer = "#80000000"
        near(pixel(100, 20), Qt.color("#606060"), "half black over the fill")
        s.picture = ""
        near(pixel(100, 20), Qt.color("#C0C0C0"), "no picture: no layer")
    }

    // Over the picture, and only there: under a see-through picture a second
    // layer on the gradient would show.
    function test_state_layer_lies_over_the_picture_once() {
        verify(ThemeManager.select("test.gradient"))
        const s = shown(make({ slot: "primary", width: 200, height: 40,
                               picture: ThemeTestHelper.pictureUrl("png", 40, 40, "#80C00000", "#800000C0") }))
        const before = pixel(100, 5)
        s.stateLayer = "#80000000"
        const after = pixel(100, 5)
        near(after, Qt.rgba(before.r / 2, before.g / 2, before.b / 2, 1), "half black over it, once")
    }

    // Read at the screen's size, as a host painting the rest of the window
    // asks, so a resize reads nothing again; and kept out of Qt's image
    // cache, which every engine in the process shares.
    function test_picture_is_read_at_the_screens_size_and_not_cached() {
        const s = shown(make({ slot: "background", picture: picture(), width: 400, height: 400 }))
        compare(s.pictureItem.sourceSize, Qt.size(Screen.width * Screen.devicePixelRatio,
                                                   Screen.height * Screen.devicePixelRatio))
        verify(!s.pictureItem.cache)
    }

    function test_switching_theme_swaps_fill_and_gradient() {
        failOnWarning(/./)
        const s = make({ slot: "primary", color: "#336699", width: 200, height: 40 })
        verify(ThemeManager.select("test.gradient"))
        verify(s.hasGradient)
        near(pixel(0, 20), primaryLeft)
        verify(ThemeManager.select("dark"))
        verify(!s.hasGradient)
        near(pixel(100, 20), Qt.color("#336699"))
        verify(ThemeManager.select("test.gradient"))
        verify(s.hasGradient)
    }
}
