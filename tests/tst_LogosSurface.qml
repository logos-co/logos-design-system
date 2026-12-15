import QtQuick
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

    function test_border_and_radius_on_the_gradient() {
        verify(ThemeManager.select("test.gradient"))
        const s = make({ slot: "primary", width: 200, height: 40, radius: 20 })
        s.border.width = 4
        s.border.color = "#00FF00"
        near(pixel(100, 1), Qt.color("#00FF00"), "border")
        near(pixel(1, 1), pixel(300, 300), "outside the rounded corner")
        near(pixel(10, 20), primaryAt(10 / 200), "inside")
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
