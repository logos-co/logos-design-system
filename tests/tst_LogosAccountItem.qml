import QtQuick
import QtQuick.Controls
import QtTest

import Logos.Theme
import Logos.Controls
import LogosTests

TestCase {
    id: root
    name: "LogosAccountItem"
    width: 600
    height: 400
    // Input can't reach anything in an invisible TestCase, the default.
    visible: true
    when: windowShown

    readonly property string fullKey: "8552fc20a1b2c3d4e5f60718293a4b5c6d7e8f9087c02a"

    Component {
        id: itemComponent
        LogosAccountItem {
            width: 400
            title: "Savings"
            key: root.fullKey
            value: "1,250.00 TT"
        }
    }

    function create(properties) {
        const item = createTemporaryObject(itemComponent, root, properties || {})
        verify(item)
        waitForRendering(item)
        return item
    }

    function cleanup() {
        ThemeManager.setDensity("")
    }

    function test_aliases_resolve() {
        const item = create()
        verify(item.titleItem)
        verify(item.keyItem)
        verify(item.valueItem)
        verify(item.copyButtonItem)
    }

    // ---- The key ----

    function test_key_is_shortened_to_its_ends() {
        const item = create()
        compare(item.shortKey, "8552fc20…87c02a")
        compare(item.keyItem.text, "8552fc20…87c02a")
    }

    function test_head_and_tail_are_configurable() {
        const item = create({ keyHead: 6, keyTail: 4 })
        compare(item.shortKey, "8552fc…c02a")
        item.keyTail = 0
        compare(item.shortKey, "8552fc…")
    }

    function test_short_key_shows_whole() {
        const item = create({ key: "abcdefghijklmno" })
        // 15 characters: 8 + 6 and the ellipsis would save nothing.
        compare(item.shortKey, "abcdefghijklmno")
        item.key = "abcdefghijklmnop"
        compare(item.shortKey, "abcdefgh…klmnop")
    }

    // ---- Title and value ----

    function test_title_over_the_key() {
        const item = create()
        verify(item.titleItem.visible)
        compare(item.titleItem.text, "Savings")
        const titleBottom = item.titleItem.mapToItem(item, 0, item.titleItem.height).y
        verify(item.keyItem.mapToItem(item, 0, 0).y >= titleBottom - 0.5)
        compare(item.keyItem.color, Theme.palette.textSecondary)
    }

    function test_untitled_key_is_the_headline() {
        const item = create({ title: "" })
        verify(!item.titleItem.visible)
        compare(item.keyItem.font.pixelSize, Theme.typography.primaryText)
        compare(item.keyItem.color, Theme.palette.text)
    }

    function test_value_on_the_right_in_the_accent() {
        const item = create()
        verify(item.valueItem.visible)
        compare(item.valueItem.color, Theme.palette.primary)
        verify(!item.stacked)
        const right = item.valueItem.mapToItem(item, item.valueItem.width, 0).x
        fuzzyCompare(right, item.width - item.rightPadding, 0.5)
    }

    function test_value_colour_is_configurable() {
        const item = create({ valueColor: "#00ff00" })
        compare(item.valueItem.color.toString(), "#00ff00")
    }

    function test_no_value() {
        const item = create({ value: "" })
        verify(!item.valueItem.visible)
        verify(!item.stacked)
    }

    function test_long_title_elides() {
        const item = create({ title: "A very long account name that cannot fit beside its balance at all" })
        verify(item.titleItem.truncated)
        verify(!item.stacked)
    }

    // ---- Narrow ----

    function test_value_goes_under_when_it_does_not_fit() {
        const item = create({ value: "123,456,789.000000 TestToken" })
        item.width = 240
        verify(item.stacked)
        waitForItemPolished(item.contentItem)
        const keyBottom = item.keyItem.mapToItem(item, 0, item.keyItem.height).y
        verify(item.valueItem.mapToItem(item, 0, 0).y >= keyBottom - 0.5)
        fuzzyCompare(item.valueItem.mapToItem(item, 0, 0).x, item.leftPadding, 0.5)
        // Back beside it when there is room again.
        item.width = 560
        verify(!item.stacked)
    }

    function test_phone_width_fits() {
        const item = create({ width: 358, copyable: true, value: "1,250.000000 TestToken" })
        waitForItemPolished(item.contentItem)
        for (const part of [item.titleItem, item.keyItem, item.valueItem, item.copyButtonItem]) {
            const right = part.mapToItem(item, part.width, 0).x
            verify(right <= item.width + 0.5, part + " ends at " + right)
        }
    }

    // ---- Copy ----

    function test_copy_button_hidden_by_default() {
        const item = create()
        verify(!item.copyButtonItem.visible)
    }

    function test_copy_button_copies_the_full_key() {
        const item = create({ copyable: true })
        verify(item.copyButtonItem.visible)
        compare(item.copyButtonItem.value, root.fullKey)
        const spy = createTemporaryObject(spyComponent, root, { target: item, signalName: "copied" })
        item.copyButtonItem.copy()
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], root.fullKey)
    }

    Component {
        id: spyComponent
        SignalSpy {}
    }

    // In a list every row's button is named for its own account.
    function test_copy_button_is_named_for_what_it_copies() {
        const item = create({ copyable: true })
        compare(item.copyButtonItem.Accessible.name, "Copy key: Savings")
        item.title = ""
        compare(item.copyButtonItem.Accessible.name, "Copy key: 8552fc20…87c02a")
    }

    function test_touch_copy_button_is_a_touch_target() {
        ThemeManager.setDensity("touch")
        const item = create({ copyable: true })
        verify(item.copyButtonItem.width >= Theme.size.touchTarget)
        verify(item.implicitHeight >= Theme.size.touchTarget)
    }

    // ---- In a delegate ----

    Component {
        id: delegateComponent
        LogosItemDelegate {
            width: 400
            // Two lines: taller than a one-line row.
            implicitHeight: Math.max(Theme.controls.listItem.height,
                                     implicitContentHeight + topPadding + bottomPadding)
            contentItem: LogosAccountItem {
                title: "Savings"
                key: root.fullKey
                value: "1 TT"
            }
        }
    }

    function test_works_as_a_delegates_content() {
        const delegate = createTemporaryObject(delegateComponent, root)
        verify(delegate)
        waitForRendering(delegate)
        const content = delegate.contentItem
        compare(content.shortKey, "8552fc20…87c02a")
        fuzzyCompare(content.width, delegate.availableWidth, 0.5)
        verify(delegate.implicitHeight >= content.implicitHeight)
    }

    function test_not_a_tab_stop() {
        const item = create()
        compare(item.activeFocusOnTab, false)
        compare(item.focusPolicy, Qt.NoFocus)
    }

    function test_accessible_name() {
        const item = create()
        compare(item.Accessible.name, "Savings, 8552fc20…87c02a, 1,250.00 TT")
        item.title = ""
        item.value = ""
        compare(item.Accessible.name, "8552fc20…87c02a")
    }

    function test_disabled_mutes_the_text() {
        const item = create({ enabled: false })
        compare(item.titleItem.color, Theme.palette.textMuted)
        compare(item.valueItem.color, Theme.palette.textMuted)
    }
}
