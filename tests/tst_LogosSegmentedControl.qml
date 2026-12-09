import QtQuick
import QtTest

import Logos.Theme
import Logos.Controls
import LogosTests

TestCase {
    id: root
    name: "LogosSegmentedControl"
    width: 600
    height: 120
    // Input can't reach anything in an invisible TestCase, the default.
    visible: true
    when: windowShown

    // An app with no state of its own to bind: it moves the choice itself.
    Component {
        id: segmentedComponent
        LogosSegmentedControl {
            width: 300
            model: ["Public", "Private", "Shielded"]
            onActivated: index => currentIndex = index
        }
    }

    // The control alone, with no app taking activated().
    Component {
        id: bareComponent
        LogosSegmentedControl {
            width: 300
            model: ["Public", "Private", "Shielded"]
        }
    }

    // The header's example: currentIndex bound to the app's state, which
    // onActivated updates.
    Component {
        id: boundComponent
        Item {
            property alias control: control
            property alias bridge: bridge
            width: 300
            height: 60

            QtObject {
                id: bridge
                property bool toL1: true
            }

            LogosSegmentedControl {
                id: control
                width: 300
                model: ["LEZ → L1", "L1 → LEZ"]
                currentIndex: bridge.toL1 ? 0 : 1
                onActivated: index => bridge.toL1 = index === 0
            }
        }
    }

    SignalSpy {
        id: activatedSpy
        signalName: "activated"
    }

    function create(properties) {
        const control = createTemporaryObject(segmentedComponent, root, properties || {})
        verify(control)
        activatedSpy.target = control
        activatedSpy.clear()
        waitForRendering(control)
        return control
    }

    function createBound() {
        const app = createTemporaryObject(boundComponent, root)
        verify(app)
        activatedSpy.target = app.control
        activatedSpy.clear()
        waitForRendering(app)
        return app
    }

    function cleanup() {
        ThemeManager.setDensity("")
    }

    // ---- Model and selection ----

    function test_defaults() {
        const control = create()
        compare(control.count, 3)
        compare(control.currentIndex, 0)
        compare(control.currentText, "Public")
        compare(control.textAt(2), "Shielded")
        compare(control.textAt(3), "")
        verify(control.pillItem)
        verify(control.containerItem)
    }

    function test_object_options() {
        const control = create({ model: [{ text: "LEZ → L1" }, { text: "L1 → LEZ", enabled: false }] })
        compare(control.count, 2)
        compare(control.textAt(0), "LEZ → L1")
        compare(control.buttonAt(0).labelItem.text, "LEZ → L1")
        verify(control.buttonAt(0).enabled)
        verify(!control.buttonAt(1).enabled)
    }

    function test_model_change_rebuilds_segments() {
        const control = create()
        control.model = ["A", "B"]
        compare(control.count, 2)
        verify(control.buttonAt(1))
        verify(!control.buttonAt(2))
    }

    function test_click_chooses_and_activates() {
        const control = create()
        mouseClick(control.buttonAt(2))
        compare(control.currentIndex, 2)
        compare(activatedSpy.count, 1)
        compare(activatedSpy.signalArguments[0][0], 2)
    }

    function test_click_on_chosen_activates_again() {
        const control = create()
        mouseClick(control.buttonAt(0))
        compare(control.currentIndex, 0)
        compare(activatedSpy.count, 1)
    }

    // ---- The app owns currentIndex ----

    function test_control_never_writes_currentIndex() {
        const control = createTemporaryObject(bareComponent, root)
        activatedSpy.target = control
        activatedSpy.clear()
        waitForRendering(control)
        mouseClick(control.buttonAt(2))
        compare(activatedSpy.count, 1)
        compare(activatedSpy.signalArguments[0][0], 2)
        compare(control.currentIndex, 0)
        control.forceActiveFocus()
        keyClick(Qt.Key_Right)
        compare(activatedSpy.count, 2)
        compare(activatedSpy.signalArguments[1][0], 1)
        compare(control.currentIndex, 0)
    }

    // A click, then the app resets its state (say, after a transfer): the
    // control follows the app, as its binding still holds.
    function test_binding_survives_a_click_and_an_app_reset() {
        const app = createBound()
        compare(app.control.currentIndex, 0)
        mouseClick(app.control.buttonAt(1))
        verify(!app.bridge.toL1)
        compare(app.control.currentIndex, 1)
        app.bridge.toL1 = true
        compare(app.control.currentIndex, 0)
        compare(app.control.currentText, "LEZ → L1")
    }

    function test_binding_survives_keys_and_an_app_reset() {
        const app = createBound()
        app.control.forceActiveFocus()
        keyClick(Qt.Key_Right)
        verify(!app.bridge.toL1)
        compare(app.control.currentIndex, 1)
        app.bridge.toL1 = true
        compare(app.control.currentIndex, 0)
        keyClick(Qt.Key_End)
        compare(app.control.currentIndex, 1)
        app.bridge.toL1 = true
        compare(app.control.currentIndex, 0)
    }

    function test_setting_currentIndex_does_not_activate() {
        const control = create()
        control.currentIndex = 1
        compare(control.currentText, "Private")
        compare(activatedSpy.count, 0)
    }

    function test_disabled_option_ignores_clicks() {
        const control = create({ model: ["A", { text: "B", enabled: false }, "C"] })
        mouseClick(control.buttonAt(1))
        compare(control.currentIndex, 0)
        compare(activatedSpy.count, 0)
    }

    function test_disabled_control_ignores_clicks() {
        const control = create({ enabled: false })
        mouseClick(control.buttonAt(1))
        compare(control.currentIndex, 0)
        compare(activatedSpy.count, 0)
    }

    // ---- Layout ----

    function test_segments_share_the_width_equally() {
        const control = create()
        const share = control.width / 3
        for (let i = 0; i < 3; ++i) {
            const segment = control.buttonAt(i)
            fuzzyCompare(segment.width, share, 0.01)
            fuzzyCompare(segment.x, i * share, 0.01)
            compare(segment.height, control.height)
        }
    }

    function test_segments_follow_the_width() {
        const control = create()
        control.width = 450
        fuzzyCompare(control.buttonAt(1).width, 150, 0.01)
        fuzzyCompare(control.buttonAt(2).x, 300, 0.01)
    }

    function test_pill_sits_under_the_chosen_segment() {
        const control = create({ animationDuration: 0 })
        control.currentIndex = 2
        const segment = control.buttonAt(2)
        const inset = Theme.controls.segmented.inset
        tryCompare(control.pillItem, "x", segment.x + inset)
        fuzzyCompare(control.pillItem.width, segment.width - 2 * inset, 0.01)
        verify(control.pillItem.visible)
    }

    function test_no_pill_without_a_choice() {
        const control = create({ currentIndex: -1 })
        compare(control.currentText, "")
        verify(!control.pillItem.visible)
    }

    function test_implicit_width_fits_every_label() {
        const control = create({ model: ["A", "A much longer option"] })
        const widest = Math.max(control.buttonAt(0).implicitWidth, control.buttonAt(1).implicitWidth)
        compare(control.implicitWidth, 2 * widest)
        // The chosen label is bold; reserving its bold width keeps the
        // implicit width steady.
        const before = control.implicitWidth
        control.currentIndex = 1
        compare(control.implicitWidth, before)
    }

    function test_long_label_elides_in_a_narrow_control() {
        const control = create({ width: 200, model: ["Short", "A label far too long for its share"] })
        compare(control.buttonAt(1).labelItem.elide, Text.ElideRight)
        verify(control.buttonAt(1).labelItem.truncated)
        // Still named in full.
        compare(control.buttonAt(1).Accessible.name, "A label far too long for its share")
    }

    function test_content_item_holds_the_pill_and_the_segments() {
        const control = create()
        compare(control.pillItem.parent, control.contentItem)
        for (let i = 0; i < control.count; ++i)
            compare(control.buttonAt(i).parent, control.contentItem)
    }

    function test_mirrored_layout_reverses_the_segments() {
        const control = create()
        control.LayoutMirroring.enabled = true
        fuzzyCompare(control.buttonAt(0).x, 2 * control.width / 3, 0.01)
        fuzzyCompare(control.buttonAt(2).x, 0, 0.01)
    }

    // ---- Keyboard ----

    function test_is_one_tab_stop() {
        const control = create()
        compare(control.activeFocusOnTab, true)
        for (let i = 0; i < control.count; ++i)
            compare(control.buttonAt(i).focusPolicy, Qt.NoFocus)
    }

    function test_click_focuses_the_control_and_keys_follow() {
        const control = create()
        verify(!control.activeFocus)
        mouseClick(control.buttonAt(1))
        verify(control.activeFocus)
        // A mouse focus reason: no focus ring after a click.
        verify(!control.visualFocus)
        keyClick(Qt.Key_Right)
        compare(control.currentIndex, 2)
        compare(activatedSpy.count, 2)
    }

    function test_no_click_focus_without_a_click_focus_policy() {
        const control = create({ focusPolicy: Qt.TabFocus })
        mouseClick(control.buttonAt(1))
        verify(!control.activeFocus)
        compare(control.currentIndex, 1)
    }

    function test_arrow_keys_move_the_choice() {
        const control = create()
        control.forceActiveFocus()
        keyClick(Qt.Key_Right)
        compare(control.currentIndex, 1)
        keyClick(Qt.Key_Down)
        compare(control.currentIndex, 2)
        // Stops at the end.
        keyClick(Qt.Key_Right)
        compare(control.currentIndex, 2)
        keyClick(Qt.Key_Left)
        compare(control.currentIndex, 1)
        keyClick(Qt.Key_Up)
        compare(control.currentIndex, 0)
        compare(activatedSpy.count, 4)
    }

    function test_home_and_end() {
        const control = create({ currentIndex: 1 })
        control.forceActiveFocus()
        keyClick(Qt.Key_End)
        compare(control.currentIndex, 2)
        keyClick(Qt.Key_Home)
        compare(control.currentIndex, 0)
    }

    function test_keys_skip_disabled_options() {
        const control = create({ model: ["A", { text: "B", enabled: false }, "C"] })
        control.forceActiveFocus()
        keyClick(Qt.Key_Right)
        compare(control.currentIndex, 2)
        keyClick(Qt.Key_Left)
        compare(control.currentIndex, 0)
    }

    function test_mirrored_keys_follow_the_layout() {
        const control = create()
        control.LayoutMirroring.enabled = true
        control.forceActiveFocus()
        keyClick(Qt.Key_Left)
        compare(control.currentIndex, 1)
    }

    function test_keys_from_no_choice() {
        const control = create({ currentIndex: -1 })
        control.forceActiveFocus()
        keyClick(Qt.Key_Right)
        compare(control.currentIndex, 0)
    }

    // ---- Accessibility ----

    function test_segments_are_radio_buttons() {
        const control = create({ currentIndex: 1 })
        compare(control.buttonAt(1).Accessible.role, Accessible.RadioButton)
        compare(control.buttonAt(1).Accessible.name, "Private")
        verify(control.buttonAt(1).Accessible.checked)
        verify(!control.buttonAt(0).Accessible.checked)
    }

    // ---- Density and touch ----

    function test_desktop_height_is_the_token() {
        const control = create()
        compare(control.height, Theme.controls.segmented.height)
    }

    function test_touch_gives_every_segment_a_touch_target() {
        ThemeManager.setDensity("touch")
        const control = create({ model: ["A", "B"] })
        verify(control.height >= Theme.size.touchTarget, "height " + control.height)
        for (let i = 0; i < control.count; ++i) {
            verify(control.buttonAt(i).height >= Theme.size.touchTarget)
            verify(control.buttonAt(i).implicitWidth >= Theme.size.touchTarget)
        }
    }

    function test_phone_width_fills_and_fits() {
        const control = create({ width: 358, model: ["Public", "Private", "Shielded", "Bridge"] })
        const last = control.buttonAt(3)
        verify(last.x + last.width <= control.width + 0.01)
        for (let i = 0; i < control.count; ++i)
            fuzzyCompare(control.buttonAt(i).width, 358 / 4, 0.01)
    }
}
