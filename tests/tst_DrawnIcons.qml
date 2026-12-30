import QtQuick
import QtTest

import Logos.Theme
import Logos.Controls
import LogosTests

// What a person sees of the icons, and of a card whose theme gives it a
// shadow: read from the picture, since Qt Quick's software renderer leaves out
// every effect without a word. CTest runs all tests with that renderer too
// (LogosDesignSystemTestsSoftware); Basecamp and its apps use it on Linux.
Item {
    id: root
    width: 400
    height: 300

    Rectangle { anchors.fill: parent; color: "black" }

    Component { id: icon; LogosIcon { width: 40; height: 40; source: "qrc:/test-icon.png"; color: "#00FF00" } }
    Component { id: artwork; LogosArtwork { width: 40; height: 40; source: "qrc:/test-icon.png" } }
    Component { id: iconButton; LogosIconButton { flat: true; iconSource: "qrc:/test-icon.png"; iconColor: "#00FF00" } }
    Component { id: searchBar; LogosSearchBar { width: 180; iconSource: "qrc:/test-icon.png"; iconColor: "#00FF00" } }
    Component { id: tabButton; LogosTabButton { text: ""; iconSource: "qrc:/test-icon.png"; inactiveColor: "#00FF00"; activeColor: "#00FF00" } }
    Component { id: comboBox; LogosComboBox { width: 180; model: ["one"]; indicatorColor: "#00FF00" } }
    Component { id: frame; LogosFrame { width: 100; height: 60; backgroundColor: "#00FF00" } }
    Component { id: tile; LogosTile { label: "App" } }
    Component { id: statCard; LogosStatCard { width: 160; label: "Peers"; value: "12" } }

    TestCase {
        name: "DrawnIcons"
        when: windowShown

        function cleanup() {
            ThemeManager.select("dark")
        }

        function test_the_renderer_asked_for() {
            const asked = ThemeTestHelper.environment("QT_QUICK_BACKEND")
            if (asked !== "software")
                skip("whichever renderer Qt takes")
            compare(root.GraphicsInfo.api, GraphicsInfo.Software)
        }

        function shown(component) {
            const item = createTemporaryObject(component, root)
            verify(item)
            waitForRendering(item)
            return item
        }
        // The picture's colour in the middle of `item`.
        function middle(item) {
            const at = item.mapToItem(root, item.width / 2, item.height / 2)
            return grabImage(root).pixel(Math.floor(at.x), Math.floor(at.y))
        }
        // An effect keeps the source's brightness, the software renderer paints
        // the colour itself: green in both.
        function isGreen(c) {
            return c.g > 0.2 && c.r < c.g / 2 && c.b < c.g / 2
        }

        function test_an_icon_shows_in_its_colour_data() {
            return [
                { tag: "LogosIcon", component: icon, part: i => i },
                { tag: "LogosIconButton", component: iconButton, part: i => i.iconImage },
                { tag: "LogosSearchBar", component: searchBar, part: i => i.iconItem },
                { tag: "LogosTabButton", component: tabButton, part: i => i.iconItem },
                { tag: "LogosComboBox", component: comboBox,
                  part: i => { i.indicator.source = "qrc:/test-icon.png"; return i.indicator } },
            ]
        }
        function test_an_icon_shows_in_its_colour(data) {
            const part = data.part(shown(data.component))
            tryVerify(() => isGreen(middle(part)), 2000, "it shows")
        }

        function test_an_icon_takes_a_new_colour() {
            const item = shown(icon)
            tryVerify(() => isGreen(middle(item)))
            item.color = "#0000FF"
            tryVerify(() => { const c = middle(item); return c.b > 0.05 && c.g < c.b / 2 && c.r < c.b / 2 })
        }

        // Qt's own item for icons keeps what it had, or shows the next one in
        // another size.
        function test_an_icon_whose_picture_goes_or_cannot_be_read() {
            const item = shown(icon)
            tryVerify(() => isGreen(middle(item)))
            for (const source of ["", "qrc:/not-there.png"]) {
                item.source = source
                tryVerify(() => Qt.colorEqual(middle(item), "black"), 2000, "nothing for " + source)
                item.source = "qrc:/test-icon.png"
                tryVerify(() => isGreen(middle(item)), 2000, "it shows after " + source)
                const at = item.mapToItem(root, 2, 2)
                verify(isGreen(grabImage(root).pixel(at.x, at.y)), "as large as before")
            }
        }

        function test_an_artwork_keeps_its_own_colours_data() {
            return [ { tag: "square", radius: 0 }, { tag: "rounded", radius: 8 } ]
        }
        function test_an_artwork_keeps_its_own_colours(data) {
            const item = shown(artwork)
            item.radius = data.radius
            tryVerify(() => { const c = middle(item); return c.r > 0.9 && c.g < 0.1 && c.b < 0.1 })
        }

        // Without a colour an icon is shown as it is: how Basecamp shows an
        // app's own icon.
        function test_an_icon_without_a_colour_keeps_its_own() {
            const item = shown(icon)
            item.color = "transparent"
            tryVerify(() => { const c = middle(item); return c.r > 0.9 && c.g < 0.1 && c.b < 0.1 })
        }

        // test.controls gives every card a shadow.
        function test_a_card_with_a_shadow_shows_data() {
            return [
                { tag: "LogosFrame", component: frame, part: i => i.backgroundItem },
                { tag: "LogosTile", component: tile, part: i => i.plateItem },
                { tag: "LogosStatCard", component: statCard, part: i => i.backgroundItem },
            ]
        }
        function test_a_card_with_a_shadow_shows(data) {
            verify(ThemeManager.select("test.controls"))
            const plate = data.part(shown(data.component))
            verify(Theme.controls.card.shadow.a > 0)
            // Beside its middle, where nothing is written, and inside its border.
            tryVerify(() => {
                const at = plate.mapToItem(root, plate.width / 2, plate.height - plate.border.width - 3)
                return !Qt.colorEqual(grabImage(root).pixel(Math.floor(at.x), Math.floor(at.y)), "black")
            }, 2000, "it shows")
        }
    }
}
