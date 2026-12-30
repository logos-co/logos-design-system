import QtQuick
import QtQuick.Layouts
import QtTest

import Logos.Theme
import Logos.Controls

TestCase {
    id: root
    name: "LogosTabBar"
    width: 600
    height: 80
    // Visible, so an item's visible reads what it shows (the scroll arrows).
    visible: true
    when: windowShown

    LogosTabBar {
        id: bar
        animationDuration: 0
        width: root.width
        height: 40

        LogosTabButton { text: "One" }
        LogosTabButton { text: "Two" }
        LogosTabButton { text: "Three" }
    }

    // Reproduces the wallet's exact nesting: a StackLayout whose second page is an
    // Item wrapping an anchors-filled ColumnLayout that holds the bar. The bar is
    // therefore laid out while its page is not current.
    Item {
        id: host
        width: root.width
        height: 120

        ColumnLayout {
            anchors.fill: parent

            LogosTabBar {
                id: outerBar
                Layout.fillWidth: true
                animationDuration: 0
                LogosTabButton { text: "Transfer" }
                LogosTabButton { text: "Bridge" }
            }

            StackLayout {
                id: pages
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: outerBar.currentIndex

                Item {}

                Item {
                    ColumnLayout {
                        anchors.fill: parent
                        LogosTabBar {
                            id: nestedBar
                            Layout.fillWidth: true
                            animationDuration: 0
                            spacing: 8
                            LogosTabButton { text: "Withdraw" }
                            LogosTabButton { text: "Claim Deposit" }
                        }
                        Item { Layout.fillHeight: true }
                    }
                }
            }
        }
    }

    // A spacing bound to a token settles once the tabs are in.
    Component {
        id: boundSpacing
        LogosTabBar {
            spacing: Theme.spacing.large
            LogosTabButton { text: "All" }
            LogosTabButton { text: "Installed" }
            LogosTabButton { text: "Not Installed" }
        }
    }

    // The bar's implicit width is its tabs' and the spacing between them; with
    // a bound spacing it moved under its own binding, a binding loop.
    function test_a_bound_spacing_makes_no_binding_loop() {
        failOnWarning(/Binding loop/)
        const b = createTemporaryObject(boundSpacing, root)
        waitForRendering(b)
        let tabs = 0
        for (let i = 0; i < b.contentChildren.length; ++i)
            tabs += b.contentChildren[i].implicitWidth
        fuzzyCompare(b.implicitWidth, tabs + 2 * Theme.spacing.large + b.leftPadding + b.rightPadding, 0.5)
        b.width = 600
        waitForRendering(b)
        fuzzyCompare(b.implicitWidth, tabs + 2 * Theme.spacing.large + b.leftPadding + b.rightPadding, 0.5,
                     "not the widths it lays the tabs out at")
    }

    // A tab given its own width, as Qt's TabBar allows, in a bar given one.
    Component {
        id: sizedTab
        LogosTabBar {
            width: 400
            spacing: Theme.spacing.large
            LogosTabButton { text: "All" }
            LogosTabButton { text: "Transactions"; width: 180 }
        }
    }

    // A tab given its own width keeps it, as in Qt's TabBar, and the other
    // takes what is left. The bar counts each at its implicit width, which is
    // why such a bar needs a width of its own.
    function test_a_tab_with_its_own_width_keeps_it() {
        failOnWarning(/Binding loop/)
        const b = createTemporaryObject(sizedTab, root)
        waitForRendering(b)
        const all = b.contentChildren[0], sized = b.contentChildren[1]
        compare(sized.width, 180)
        fuzzyCompare(all.width, b.availableWidth - 180 - Theme.spacing.large, 0.5, "the other takes what is left")
        fuzzyCompare(b.implicitWidth, all.implicitWidth + sized.implicitWidth + Theme.spacing.large
                                      + b.leftPadding + b.rightPadding, 0.5, "each at its implicit width")
    }

    // Tabs given more width than the bar has scroll, as in Qt's TabBar: the
    // current one comes into view, the last too.
    Component {
        id: wideTabs
        LogosTabBar {
            width: 300
            animationDuration: 0
            LogosTabButton { text: "One"; width: 150 }
            LogosTabButton { text: "Two"; width: 150 }
            LogosTabButton { text: "Three"; width: 150 }
        }
    }

    function test_tabs_wider_than_the_bar_scroll_to_the_last() {
        const b = createTemporaryObject(wideTabs, root)
        waitForRendering(b)
        verify(b.contentItem.contentWidth > b.width, "wider than the bar")
        b.currentIndex = 2
        waitForRendering(b)
        const last = b.contentChildren[2]
        const x = last.mapToItem(b, 0, 0).x
        verify(x >= 0 && x + last.width <= b.width + 0.5, "the last tab in view, at " + x)
    }

    // Tabs that don't fit the bar side by side.
    Component {
        id: crowdedTabs
        LogosTabBar {
            width: 200
            animationDuration: 0
            LogosTabButton { text: "Overview" }
            LogosTabButton { text: "Transactions" }
            LogosTabButton { text: "Settings" }
            LogosTabButton { text: "Accounts" }
        }
    }

    // Labels of very different lengths: they fit side by side, but not at an
    // equal share each.
    Component {
        id: unevenTabs
        LogosTabBar {
            animationDuration: 0
            LogosTabButton { text: "A" }
            LogosTabButton { text: "B" }
            LogosTabButton { text: "Everything else there is" }
        }
    }

    function implicitSum(b) {
        let sum = 0
        for (let i = 0; i < b.contentChildren.length; ++i)
            sum += b.contentChildren[i].implicitWidth
        return sum + Math.max(0, b.contentChildren.length - 1) * b.spacing
    }

    // The bar sizes the tabs Qt squeezes once Qt's layout pass is over.
    function verifyWhole(b) {
        tryVerify(function() {
            for (let i = 0; i < b.contentChildren.length; ++i) {
                const tab = b.contentChildren[i]
                if (tab.width < tab.implicitWidth - 0.5)
                    return false
            }
            return true
        }, 1000, "every tab at least as wide as its label")
        waitForRendering(b)
    }

    // Tabs too wide for the bar keep their labels whole and scroll, with the
    // current one, and the indicator under it, in view.
    function test_crowded_tabs_keep_their_labels_whole_and_scroll() {
        failOnWarning(/Binding loop/)
        const b = createTemporaryObject(crowdedTabs, root)
        waitForRendering(b)
        verifyWhole(b)
        verify(b.contentItem.contentWidth > b.availableWidth, "the tabs scroll")
        verify(b.clip, "tabs scrolled out of view stay inside the bar")
        b.currentIndex = 3
        waitForRendering(b)
        const last = b.contentChildren[3]
        const x = last.mapToItem(b, 0, 0).x
        verify(x >= 0 && x + last.width <= b.width + 0.5, "the current tab in view, at " + x)
        tryVerify(function() { return Math.abs(b.indicatorItem.x - last.mapToItem(b, 0, 0).x) < 1 },
                  1000, "the indicator under the current tab")
    }

    // The current tab is in view, its edges inside the bar.
    function verifyCurrentInView(b, what) {
        tryVerify(function() {
            const tab = b.contentChildren[b.currentIndex]
            const x = tab.mapToItem(b, 0, 0).x
            return x >= -0.5 && x + tab.width <= b.width + 0.5
        }, 1000, what)
    }

    // A bar that is crowded from the start opens on its current tab, not
    // scrolled away from it.
    function test_a_crowded_bar_opens_on_its_current_tab() {
        failOnWarning(/Binding loop/)
        const b = createTemporaryObject(crowdedTabs, root)
        waitForRendering(b)
        verifyWhole(b)
        verifyCurrentInView(b, "the first tab in view")
        compare(b.contentItem.contentX, b.contentItem.originX, "not scrolled")
    }

    // A bar that narrows until it is crowded, as a window does, keeps its
    // current tab in view; one that widens until the tabs fit scrolls back.
    function test_a_bar_that_narrows_keeps_its_current_tab_in_view() {
        failOnWarning(/Binding loop/)
        for (const current of [0, 1, 3]) {
            const b = createTemporaryObject(crowdedTabs, root)
            b.width = 800
            b.currentIndex = current
            waitForRendering(b)
            b.width = 200
            waitForRendering(b)
            verifyWhole(b)
            verifyCurrentInView(b, "tab " + current + " in view")
            b.width = 800
            waitForRendering(b)
            tryCompare(b.contentItem, "contentX", b.contentItem.originX, 1000, "back at the start")
        }
    }

    // A bar that scrolls says so: a › while tabs are out of view on the right,
    // a ‹ while some are on the left, and a tap on one scrolls that way
    // without changing the current tab.
    function test_a_scrolling_bar_shows_arrows_where_tabs_are_out_of_view() {
        failOnWarning(/Binding loop/)
        const b = createTemporaryObject(crowdedTabs, root)
        waitForRendering(b)
        verifyWhole(b)
        const arrows = b.scrollArrowsItem
        tryVerify(() => arrows.rightItem.visible, 1000, "› with tabs out of view on the right")
        verify(!arrows.leftItem.visible, "no ‹ at the start")

        const start = b.contentItem.contentX
        mouseClick(arrows.rightItem)
        tryVerify(() => b.contentItem.contentX > start + 1, 1000, "scrolled right")
        compare(b.currentIndex, 0, "the current tab stays")
        tryVerify(() => arrows.leftItem.visible, 1000, "‹ once tabs are out of view on the left")

        for (let i = 0; i < 6 && arrows.rightItem.visible; ++i) {
            mouseClick(arrows.rightItem)
            wait(50)
        }
        tryVerify(() => !arrows.rightItem.visible, 1000, "no › at the end")

        mouseClick(arrows.leftItem)
        tryVerify(() => arrows.rightItem.visible, 1000, "› again after scrolling back")
    }

    function test_a_mirrored_bar_keeps_each_arrow_at_its_own_end() {
        const b = createTemporaryObject(crowdedTabs, root)
        b.LayoutMirroring.enabled = true
        b.LayoutMirroring.childrenInherit = true
        waitForRendering(b)
        const arrows = b.scrollArrowsItem
        compare(arrows.leftItem.x, 0)
        compare(arrows.rightItem.x + arrows.rightItem.width, b.width)
    }

    // A bar whose tabs fit has nothing out of view, so no arrows.
    function test_a_bar_that_fits_shows_no_arrows() {
        const b = createTemporaryObject(crowdedTabs, root)
        b.width = 800
        waitForRendering(b)
        verify(!b.scrollArrowsItem.leftItem.visible)
        verify(!b.scrollArrowsItem.rightItem.visible)
    }

    // Labels that fit side by side but not at an equal share each keep their
    // width, and the bar is still filled.
    function test_uneven_labels_that_fit_are_not_squeezed() {
        failOnWarning(/Binding loop/)
        const b = createTemporaryObject(unevenTabs, root)
        b.width = implicitSum(b) + b.leftPadding + b.rightPadding + 20
        waitForRendering(b)
        const longest = b.contentChildren[2]
        verify((b.availableWidth - 2 * b.spacing) / 3 < longest.implicitWidth,
               "an equal share would squeeze the longest label")
        verifyWhole(b)
        fuzzyCompare(longest.mapToItem(b, 0, 0).x + longest.width - b.leftPadding,
                     b.availableWidth, 1, "the tabs fill the bar")
        verify(b.contentItem.contentWidth <= b.availableWidth + 0.5, "nothing to scroll")
    }

    // Tabs that fit at an equal share each share the bar equally, as before.
    function test_tabs_that_fit_share_the_bar_equally() {
        failOnWarning(/Binding loop/)
        const b = createTemporaryObject(crowdedTabs, root)
        b.width = 800
        waitForRendering(b)
        const share = (b.availableWidth - 3 * b.spacing) / 4
        for (let i = 0; i < 4; ++i)
            fuzzyCompare(b.contentChildren[i].width, share, 0.5)
    }

    // A bar that narrows and widens again moves between the two.
    function test_a_bar_that_narrows_and_widens_again() {
        failOnWarning(/Binding loop/)
        const b = createTemporaryObject(crowdedTabs, root)
        b.width = 800
        waitForRendering(b)
        b.width = 200
        waitForRendering(b)
        verifyWhole(b)
        b.width = 800
        waitForRendering(b)
        const share = (b.availableWidth - 3 * b.spacing) / 4
        for (let i = 0; i < 4; ++i)
            fuzzyCompare(b.contentChildren[i].width, share, 0.5, "equal shares again")
        verify(!b.clip, "nothing to clip")
    }

    // A tab given its own width keeps it in a bar too narrow for it: the bar
    // leaves the widths alone, as Qt's TabBar does.
    function test_a_tab_with_its_own_width_keeps_it_when_crowded() {
        failOnWarning(/Binding loop/)
        const b = createTemporaryObject(sizedTab, root)
        b.width = 150
        waitForRendering(b)
        compare(b.contentChildren[1].width, 180)
    }

    // A tab whose width is bound, narrower than its label.
    property real boundTabWidth: 40
    Component {
        id: boundTab
        LogosTabBar {
            width: 800
            animationDuration: 0
            LogosTabButton { text: "Overview" }
            LogosTabButton { text: "Transactions"; width: root.boundTabWidth }
            LogosTabButton { text: "Settings" }
        }
    }

    // A bound width is the app's: the bar sizes only the tabs Qt sizes, so the
    // binding still holds after the bar has been crowded.
    function test_a_bound_tab_width_survives_a_crowded_bar() {
        failOnWarning(/Binding loop/)
        root.boundTabWidth = 40
        const b = createTemporaryObject(boundTab, root)
        waitForRendering(b)
        const tab = b.contentChildren[1]
        b.width = 150
        waitForRendering(b)
        tryVerify(() => b.contentChildren[0].width >= b.contentChildren[0].implicitWidth - 0.5,
                  1000, "the others are sized")
        compare(tab.width, 40, "the bound tab keeps its width")
        b.width = 800
        waitForRendering(b)
        root.boundTabWidth = 60
        compare(tab.width, 60, "still bound")
    }

    // The tabs this bar has sized, removed from it in each way a Container
    // allows, make no errors, and the bar sizes the rest again.
    function test_a_sized_tab_removed_or_destroyed_makes_no_errors() {
        failOnWarning(/TypeError|ReferenceError|Cannot/)
        for (const how of ["removeItem", "destroy", "takeItem"]) {
            const b = createTemporaryObject(crowdedTabs, root)
            waitForRendering(b)
            verifyWhole(b)
            const tab = b.contentChildren[1]
            verify(tab.width >= tab.implicitWidth - 0.5, how + ": sized")
            if (how === "removeItem")
                b.removeItem(tab)
            else if (how === "destroy")
                tab.destroy()
            else
                b.takeItem(1).destroy()
            wait(20)
            compare(b.contentChildren.length, 3, how + ": gone")
            b.width = 800
            waitForRendering(b)
            const share = (b.availableWidth - 2 * b.spacing) / 3
            for (let i = 0; i < 3; ++i)
                fuzzyCompare(b.contentChildren[i].width, share, 0.5, how + ": equal shares again")
        }
    }

    // A bar for tabs to move into.
    Component {
        id: roomyBar
        LogosTabBar {
            width: 600
            animationDuration: 0
            LogosTabButton { text: "Home" }
        }
    }

    // A tab the bar has sized, moved to another bar, is that bar's: the first
    // lets go of it at once and leaves it alone after.
    function test_a_sized_tab_moved_to_another_bar_is_that_bars() {
        failOnWarning(/TypeError|ReferenceError|Cannot|Binding loop/)
        const from = createTemporaryObject(crowdedTabs, root)
        const to = createTemporaryObject(roomyBar, root)
        waitForRendering(from)
        verifyWhole(from)
        const tab = from.contentChildren[1]
        to.addItem(from.takeItem(1))
        waitForRendering(to)
        const share = (to.availableWidth - to.spacing) / 2
        fuzzyCompare(tab.width, share, 0.5, "an equal share of its new bar")

        // Taken out and given a width by whatever holds it next.
        const other = from.contentChildren[1]
        from.takeItem(1)
        other.width = 120
        wait(20)
        compare(other.width, 120, "the width its new holder gave it")
        other.destroy()
        from.width = 100
        waitForRendering(from)
        wait(20)
        fuzzyCompare(tab.width, share, 0.5, "the bar it left leaves it alone")
        from.width = 800
        waitForRendering(from)
        wait(20)
        fuzzyCompare(tab.width, share, 0.5, "even once that bar has room")
    }

    // A tab added to a crowded bar is sized like the rest.
    Component {
        id: extraTab
        LogosTabButton { text: "Transactions" }
    }

    function test_a_tab_added_to_a_crowded_bar_is_sized() {
        const b = createTemporaryObject(crowdedTabs, root)
        waitForRendering(b)
        verifyWhole(b)
        b.insertItem(1, createTemporaryObject(extraTab, root))
        compare(b.contentChildren.length, 5)
        verifyWhole(b)
    }

    // Many tabs, a long one among them.
    Component {
        id: manyTabs
        LogosTabBar {
            width: 360
            animationDuration: 0
            LogosTabButton { text: "Overview" }
            LogosTabButton { text: "Blocks" }
            LogosTabButton { text: "Everything you have sent" }
            LogosTabButton { text: "Wallet" }
            LogosTabButton { text: "Settings" }
            LogosTabButton { text: "Accounts" }
        }
    }

    // The current tab is in view and clear of the ‹ and › and their fades.
    function verifyClearOfArrows(b, what) {
        const arrows = b.scrollArrowsItem
        tryVerify(function() {
            const tab = b.contentChildren[b.currentIndex]
            const x = tab.mapToItem(b, 0, 0).x
            const left = arrows.leftItem.visible ? arrows.leftItem.width + Theme.spacing.large : 0
            const right = arrows.rightItem.visible ? arrows.rightItem.width + Theme.spacing.large : 0
            return x >= left - 0.5 && x + tab.width <= b.width - right + 0.5
        }, 1000, what)
    }

    // A long current tab with tabs out of view on both sides sits between the
    // arrows, whichever way the bar got there.
    function test_a_long_current_tab_sits_clear_of_both_arrows() {
        failOnWarning(/Binding loop/)
        const b = createTemporaryObject(manyTabs, root)
        waitForRendering(b)
        verifyWhole(b)
        b.currentIndex = 2
        waitForRendering(b)
        tryVerify(() => b.scrollArrowsItem.leftItem.visible && b.scrollArrowsItem.rightItem.visible,
                  1000, "tabs out of view on both sides")
        verifyClearOfArrows(b, "chosen")

        b.currentIndex = 0
        waitForRendering(b)
        b.width = 800
        waitForRendering(b)
        b.currentIndex = 2
        b.width = 360
        waitForRendering(b)
        verifyWhole(b)
        verifyClearOfArrows(b, "after the bar narrowed")

        for (const i of [3, 1, 4, 0]) {
            b.currentIndex = i
            waitForRendering(b)
            verifyClearOfArrows(b, "tab " + i)
        }
    }

    // A label that changes changes the bar's width with it.
    function test_a_longer_label_widens_the_bar() {
        const b = createTemporaryObject(boundSpacing, root)
        waitForRendering(b)
        const tab = b.contentChildren[0]
        const before = b.implicitWidth, tabBefore = tab.implicitWidth
        tab.text = "Everything there is"
        waitForRendering(b)
        verify(tab.implicitWidth > tabBefore)
        fuzzyCompare(b.implicitWidth, before + tab.implicitWidth - tabBefore, 0.5)
    }

    function init() {
        bar.indicatorColor = Theme.palette.primary
        bar.indicatorHeight = 3
        bar.trackColor = Theme.palette.borderHairline
        bar.currentIndex = 0
    }

    function test_indicator_exists_after_layout() {
        verify(bar.indicatorItem, "indicatorItem alias must resolve")
        verify(bar.indicatorItem.parent, "indicator must have a parent")
    }

    function test_track_exists() {
        verify(bar.trackItem, "trackItem alias must resolve")
        compare(bar.trackItem.color, Theme.palette.borderHairline)
    }

    function test_track_color_propagates() {
        bar.trackColor = "#abcdef"
        tryCompare(bar.trackItem, "color", "#abcdef")
    }

    function test_indicator_height_propagates() {
        bar.indicatorHeight = 6
        tryCompare(bar.indicatorItem, "height", 6)
    }

    function test_indicator_color_propagates() {
        bar.indicatorColor = "#123456"
        tryCompare(bar.indicatorItem, "color", "#123456")
    }

    function test_indicator_aligns_with_first_button_at_start() {
        const first = bar.itemAt(0)
        verify(first, "first button must exist")
        if (first.width <= 0) {
            skip("First button width 0 — TabBar's ListView delegate not realized in this environment")
        }
        // Force a refresh: the initial refresh may have run during layout
        // when the button had a transient width.
        bar.indicatorItem.refresh()
        const expectedX = first.mapToItem(bar, 0, 0).x
        tryCompare(bar.indicatorItem, "x", expectedX)
        tryCompare(bar.indicatorItem, "width", first.width)
    }

    function test_indicator_follows_currentIndex_change() {
        bar.currentIndex = 2
        const target = bar.itemAt(2)
        verify(target, "third button must exist")
        if (target.width <= 0) {
            skip("Third button width 0 — TabBar's ListView delegate not realized in this environment")
        }
        bar.indicatorItem.refresh()
        const expectedX = target.mapToItem(bar, 0, 0).x
        tryCompare(bar.indicatorItem, "x", expectedX)
        tryCompare(bar.indicatorItem, "width", target.width)
    }

    function test_indicator_y_pinned_to_bottom() {
        tryCompare(bar.indicatorItem, "y", bar.height - bar.indicatorItem.height)
    }

    // The indicator must never paint outside the bar. Before the background was
    // clipped and refresh() learned to skip un-laid-out items, a bar revealed for
    // the first time kept a position measured at zero width -- drawing the line
    // beside the bar, over whatever sat next to it, rather than under a tab.
    function test_indicator_lands_under_the_tab_when_a_nested_page_is_revealed() {
        outerBar.currentIndex = 0
        wait(50)
        outerBar.currentIndex = 1          // reveal the page holding nestedBar
        tryVerify(function() { return nestedBar.width > 0 }, 2000)
        wait(100)

        const ind = nestedBar.indicatorItem
        const btn = nestedBar.itemAt(nestedBar.currentIndex)
        verify(btn, "no current tab button")

        verify(ind.width > 0, "indicator has no width -- it was never placed")
        fuzzyCompare(ind.x, btn.mapToItem(nestedBar, 0, 0).x, 1.0)
        fuzzyCompare(ind.width, btn.width, 1.0)
    }
}
