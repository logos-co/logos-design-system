import QtQuick
import QtTest

import Logos.Theme
import Logos.Controls
import LogosTests

// LogosTextField's `suffix`: a unit inside the field at its end, which the
// text never runs under.
TestCase {
    id: root
    name: "LogosTextFieldSuffix"
    width: 400
    height: 200
    // Input can't reach anything in an invisible TestCase, the default.
    visible: true
    when: windowShown

    LogosTextField {
        id: field
        x: 20
        y: 20
        width: 240
        placeholderText: "0.00"
    }

    LogosTextField {
        id: plain
        x: 20
        y: 100
        width: 240
        placeholderText: "0.00"
    }

    Component {
        id: customBackgroundComponent
        LogosTextField {
            x: 20
            y: 150
            width: 240
            suffix: "TestToken"
            background: Rectangle { color: "white" }
        }
    }

    function init() {
        field.suffix = "TestToken"
        field.text = ""
        field.enabled = true
        root.forceActiveFocus()
    }

    function initTestCase() {
        waitForRendering(field)
    }

    function cleanup() {
        ThemeManager.setDensity("")
    }

    function test_no_suffix_by_default() {
        compare(plain.suffix, "")
        verify(!plain.suffixItem.visible)
    }

    function test_no_suffix_changes_nothing() {
        // The text and the placeholder fill the field as before.
        compare(plain.textInput.width, plain.availableWidth)
        compare(plain.placeholderItem.width, plain.availableWidth)
        compare(plain.rightPadding, Theme.controls.field.paddingX)
        compare(plain.implicitWidth, Theme.controls.field.width)
        compare(plain.implicitHeight, Theme.controls.field.height)
    }

    function test_suffix_shows_at_the_end() {
        verify(field.suffixItem.visible)
        compare(field.suffixItem.text, "TestToken")
        const right = field.suffixItem.mapToItem(field, field.suffixItem.width, 0).x
        fuzzyCompare(right, field.width - field.rightPadding, 0.5)
    }

    function test_text_stops_short_of_the_suffix() {
        const textRight = field.textInput.mapToItem(field, field.textInput.width, 0).x
        const suffixLeft = field.suffixItem.mapToItem(field, 0, 0).x
        verify(textRight <= suffixLeft - Theme.spacing.small + 0.5,
               "text ends at " + textRight + ", suffix starts at " + suffixLeft)
        const placeholderRight = field.placeholderItem.mapToItem(field, field.placeholderItem.width, 0).x
        verify(placeholderRight <= suffixLeft)
    }

    function test_long_text_scrolls_inside_its_own_room() {
        field.text = "123456789012345678901234567890123456789012345678901234567890"
        field.textInput.cursorPosition = field.text.length
        const textRight = field.textInput.mapToItem(field, field.textInput.width, 0).x
        verify(textRight <= field.suffixItem.mapToItem(field, 0, 0).x)
        verify(field.textInput.clip)
    }

    function test_suffix_change_moves_the_text_edge() {
        const before = field.textInput.width
        field.suffix = "T"
        verify(field.textInput.width > before)
        field.suffix = ""
        compare(field.textInput.width, field.availableWidth)
    }

    function test_long_suffix_leaves_room_to_type() {
        field.suffix = "A unit with a very, very long name indeed"
        verify(field.suffixItem.width <= field.availableWidth / 2 + 0.5)
        verify(field.suffixItem.truncated)
        verify(field.textInput.width >= field.availableWidth / 2 - Theme.spacing.small - 0.5)
    }

    function test_vertically_centred() {
        const centre = field.suffixItem.mapToItem(field, 0, field.suffixItem.height / 2).y
        fuzzyCompare(centre, field.height / 2, 1)
    }

    function test_tap_on_suffix_focuses_the_field() {
        verify(!field.textInput.activeFocus)
        mouseClick(field.suffixItem)
        tryCompare(field.textInput, "activeFocus", true)
    }

    function test_typing_after_tapping_the_suffix() {
        mouseClick(field.suffixItem)
        tryCompare(field.textInput, "activeFocus", true)
        keyClick(Qt.Key_4)
        keyClick(Qt.Key_2)
        compare(field.text, "42")
    }

    // The padding takes no taps, with a suffix or without.
    function test_a_tap_on_the_padding_is_as_before() {
        mouseClick(plain, plain.width - 2, plain.height / 2)
        wait(50)
        verify(!plain.textInput.activeFocus)
        mouseClick(field, field.width - 2, field.height / 2)
        wait(50)
        verify(!field.textInput.activeFocus)
    }

    // An app may replace the background; the suffix's tap stays with it.
    function test_tap_on_suffix_focuses_with_a_replaced_background() {
        const custom = createTemporaryObject(customBackgroundComponent, root)
        verify(custom)
        waitForRendering(custom)
        verify(!custom.textInput.activeFocus)
        mouseClick(custom.suffixItem)
        tryCompare(custom.textInput, "activeFocus", true)
    }

    function test_disabled_mutes_the_suffix() {
        field.enabled = false
        compare(field.suffixItem.color, Theme.palette.textMuted)
        field.enabled = true
        compare(field.suffixItem.color, Theme.palette.textSecondary)
    }

    function test_suffix_is_the_inputs_description() {
        compare(field.textInput.Accessible.description, "TestToken")
    }

    function test_touch_keeps_the_suffix_inside() {
        ThemeManager.setDensity("touch")
        verify(field.height >= Theme.size.touchTarget)
        const right = field.suffixItem.mapToItem(field, field.suffixItem.width, 0).x
        fuzzyCompare(right, field.width - field.rightPadding, 0.5)
    }
}
