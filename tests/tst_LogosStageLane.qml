import QtQuick
import QtTest

import Logos.Theme
import Logos.Controls
import LogosTests

TestCase {
    id: root
    name: "LogosStageLane"
    width: 600
    height: 200
    // The narrow-lane tests read which labels are drawn, and nothing in an
    // invisible TestCase, the default, reads as visible.
    visible: true
    when: windowShown

    LogosStageLane {
        id: lane
        width: 480
        height: 30
        anchors.centerIn: parent
        pulseDuration: 0
        stages: [
            LogosStage { label: "Started" },
            LogosStage { label: "Online"; busyLabel: "Syncing…" },
            LogosStage { label: "Earning" }
        ]
    }

    LogosStageLane {
        id: clickable
        width: 480
        height: 30
        interactive: true
        currentIndex: 1
        stages: [
            LogosStage { label: "One" },
            LogosStage { label: "Two" },
            LogosStage { id: lockedStage; label: "Three"; enabled: false }
        ]
    }

    // A lane with the pulse actually running, so the animation can be observed
    // through what it renders rather than by poking the clock behind it.
    LogosStageLane {
        id: pulsing
        width: 480
        height: 30
        currentIndex: 1
        pulseDuration: 400
        stages: [
            LogosStage { label: "One" },
            LogosStage { label: "Two" },
            LogosStage { label: "Three" }
        ]
    }

    // Six stages in a phone-wide lane: not every label fits its segment.
    LogosStageLane {
        id: narrow
        width: 330
        height: 30
        pulseDuration: 0
        currentIndex: 2
        stages: [
            LogosStage { label: "Started" },
            LogosStage { label: "Online"; busyLabel: "Syncing…" },
            LogosStage { label: "Fund your wallet" },
            LogosStage { label: "Aged" },
            LogosStage { label: "Waiting for a slot" },
            LogosStage { label: "Earning" }
        ]
    }

    SignalSpy {
        id: clickSpy
        target: clickable
        signalName: "stageClicked"
    }

    function init() {
        clickSpy.clear()
        lane.currentIndex = -1
        lane.busy = false
        lane.failed = false
        lane.interactive = false
        lane.height = 30
    }

    function cleanup() {
        ThemeManager.setDensity("")
    }

    // ---- Public surface ----

    function test_geometry_and_palette_are_not_public() {
        // The chevron shape and the five state colours are what make a stage
        // lane recognisable and make a state mean one thing across modules.
        // They live on Theme and in `d`, not on the component.
        const internals = ["notchDepth", "stageSpacing", "cornerRadius",
                           "activeColor", "busyColor", "failedColor",
                           "doneColor", "pendingColor", "pulse", "_d"]
        for (const name of internals)
            compare(lane[name], undefined, name + " should not be public API")
    }

    // ---- Position model ----

    function test_count_reflects_the_stages() {
        compare(lane.count, 3)
    }

    function test_nothing_started_leaves_every_stage_pending() {
        lane.currentIndex = -1
        compare(lane.stateAt(0), LogosStageLane.Pending)
        compare(lane.stateAt(1), LogosStageLane.Pending)
        compare(lane.stateAt(2), LogosStageLane.Pending)
    }

    function test_earlier_stages_are_done_and_later_pending() {
        lane.currentIndex = 1
        compare(lane.stateAt(0), LogosStageLane.Done)
        compare(lane.stateAt(1), LogosStageLane.Active)
        compare(lane.stateAt(2), LogosStageLane.Pending)
    }

    function test_index_past_the_end_completes_every_stage() {
        lane.currentIndex = lane.count
        compare(lane.stateAt(0), LogosStageLane.Done)
        compare(lane.stateAt(1), LogosStageLane.Done)
        compare(lane.stateAt(2), LogosStageLane.Done)
    }

    function test_out_of_range_index_is_pending_not_an_error() {
        compare(lane.stateAt(-1), LogosStageLane.Pending)
        compare(lane.stateAt(99), LogosStageLane.Pending)
    }

    // A single index cannot express "stage 2 done while stage 1 is not", which
    // is the point: the lane is monotonic by construction.
    function test_progress_is_monotonic_by_construction() {
        lane.currentIndex = 2
        for (let i = 0; i < lane.currentIndex; i++)
            compare(lane.stateAt(i), LogosStageLane.Done)
    }

    // ---- Busy / failed ----

    function test_busy_applies_only_to_the_current_stage() {
        lane.currentIndex = 1
        lane.busy = true
        compare(lane.stateAt(0), LogosStageLane.Done)
        compare(lane.stateAt(1), LogosStageLane.Busy)
        compare(lane.stateAt(2), LogosStageLane.Pending)
    }

    function test_failed_wins_over_busy() {
        // A stage that has failed is not still "working".
        lane.currentIndex = 1
        lane.busy = true
        lane.failed = true
        compare(lane.stateAt(1), LogosStageLane.Failed)
    }

    function test_busy_label_replaces_the_label_only_while_busy() {
        lane.currentIndex = 1
        compare(lane.labelItemAt(1).label, "Online")
        lane.busy = true
        compare(lane.labelItemAt(1).label, "Syncing…")
        lane.busy = false
        compare(lane.labelItemAt(1).label, "Online")
    }

    function test_busy_label_falls_back_to_the_label() {
        lane.currentIndex = 0
        lane.busy = true
        compare(lane.labelItemAt(0).label, "Started")
    }

    // ---- Rendering ----

    function test_chevron_path_is_a_closed_rounded_outline() {
        const path = lane.segmentAt(1).outline
        verify(path.startsWith("M "))
        verify(path.endsWith("Z"))
        // Quadratics are the rounded corners; a bare polygon would have none.
        verify(path.indexOf("Q") > 0)
    }

    function test_a_busy_stage_pulses() {
        pulsing.busy = true
        const start = pulsing.segmentAt(1).fillColor.a
        tryVerify(function () { return pulsing.segmentAt(1).fillColor.a !== start },
                  3000)
    }

    function test_a_settled_lane_does_not_animate() {
        pulsing.busy = false
        const before = pulsing.segmentAt(1).fillColor
        wait(300)   // longer than a full pulse at this duration
        compare(pulsing.segmentAt(1).fillColor, before)
    }

    function test_the_pulse_does_not_rebuild_geometry() {
        // The reason this is Shapes and not a Canvas: the pulse must move the
        // fill without touching the path. A Canvas had to re-run its JS and
        // re-rasterise the whole lane on every frame of this animation.
        pulsing.busy = true
        const outline = pulsing.segmentAt(1).outline
        const start = pulsing.segmentAt(1).fillColor.a
        tryVerify(function () { return pulsing.segmentAt(1).fillColor.a !== start },
                  3000)
        compare(pulsing.segmentAt(1).outline, outline)
    }

    function test_only_the_busy_segment_responds_to_the_pulse() {
        pulsing.busy = true
        const settled = pulsing.segmentAt(0).fillColor
        const start = pulsing.segmentAt(1).fillColor.a
        tryVerify(function () { return pulsing.segmentAt(1).fillColor.a !== start },
                  3000)
        // The settled stages are untouched, so their bindings never re-run.
        compare(pulsing.segmentAt(0).fillColor, settled)
    }

    function test_geometry_follows_height() {
        // The notch depth is capped against height, so the outline has to
        // change when the lane gets shorter — this was silently stale before.
        lane.currentIndex = 1
        const tall = lane.segmentAt(1).outline
        lane.height = 10
        verify(lane.segmentAt(1).outline !== tall)
        lane.height = 30
        compare(lane.segmentAt(1).outline, tall)
    }

    // ---- Interaction ----

    function test_not_interactive_by_default() {
        compare(lane.interactive, false)
    }

    function test_interactive_emits_the_clicked_index() {
        clickable.hitAreaAt(0).clicked(null)
        compare(clickSpy.count, 1)
        compare(clickSpy.signalArguments[0][0], 0)
    }

    function test_disabled_stage_is_not_clickable() {
        // lockedStage is declared `enabled: false`, so its hit area is inert
        // while the rest of the lane stays clickable.
        tryCompare(clickable.hitAreaAt(2), "enabled", false)
        compare(clickable.hitAreaAt(0).enabled, true)

        // and it follows the stage, rather than being read once at build time
        lockedStage.enabled = true
        tryCompare(clickable.hitAreaAt(2), "enabled", true)
        lockedStage.enabled = false
        tryCompare(clickable.hitAreaAt(2), "enabled", false)
    }

    function test_no_hit_areas_when_not_interactive() {
        // A display-only lane puts nothing in front of what is beneath it.
        compare(lane.interactive, false)
        compare(lane.hitAreaAt(0), null)
    }

    // ---- Geometry ----

    function test_segments_divide_the_full_width() {
        // First segment starts at 0 and the last ends at the lane's width —
        // the chevrons divide the lane rather than sitting inside it.
        const first = clickable.hitAreaAt(0)
        const last = clickable.hitAreaAt(clickable.count - 1)
        fuzzyCompare(first.x, 0, 0.5)
        fuzzyCompare(last.x + last.width, clickable.width, 0.5)
    }

    function test_notch_depth_is_capped_by_height() {
        // A short lane must not carry points deeper than half its height, or
        // the chevrons invert into bowties. The cap is internal, so this
        // asserts the observable consequence: segments still tile the width.
        lane.height = 10
        lane.interactive = true
        const last = lane.hitAreaAt(lane.count - 1)
        fuzzyCompare(last.x + last.width, lane.width, 0.5)
        lane.height = 30
    }

    // ---- Narrow lanes ----

    // Every text the lane draws, as {x, width, text} in lane coordinates.
    function drawnTexts(l) {
        const out = []
        for (let i = 0; i < l.count; ++i) {
            const row = l.labelItemAt(i)
            for (let c = 0; c < row.children.length; ++c) {
                const t = row.children[c]
                if (!t.visible || t.width <= 0 || t.text === undefined || t.text === "")
                    continue
                const p = t.mapToItem(l, 0, 0)
                out.push({ x: p.x, width: t.width, text: t.text, stage: i })
            }
        }
        return out
    }

    function verifyApart(l) {
        const texts = drawnTexts(l)
        for (let i = 0; i < texts.length; ++i) {
            const a = texts[i]
            verify(a.x >= -0.5 && a.x + a.width <= l.width + 0.5,
                   "\"" + a.text + "\" leaves the lane at " + a.x)
            for (let j = i + 1; j < texts.length; ++j) {
                const b = texts[j]
                verify(a.x + a.width <= b.x + 0.5 || b.x + b.width <= a.x + 0.5,
                       "\"" + a.text + "\" overlaps \"" + b.text + "\"")
            }
        }
        return texts
    }

    function test_labels_never_overlap_in_a_narrow_lane_data() {
        const rows = []
        for (const interactive of [false, true]) {
            for (let i = -1; i <= 6; ++i)
                rows.push({ tag: (interactive ? "interactive, " : "") + "current " + i, index: i, interactive })
        }
        return rows
    }

    function test_labels_never_overlap_in_a_narrow_lane(data) {
        failOnWarning(/Binding loop/)
        narrow.interactive = data.interactive
        narrow.currentIndex = data.index
        narrow.busy = data.index === 1
        waitForRendering(narrow)
        verifyApart(narrow)
        narrow.busy = false
        narrow.interactive = false
    }

    // Before the first stage starts a narrow lane names the first, what comes
    // next; once every stage is done, the last, with its ✓.
    function test_a_narrow_lane_names_a_stage_before_and_after_data() {
        return [
            { tag: "nothing started", index: -1, stage: 0, text: "Started" },
            { tag: "every stage done", index: 6, stage: 5, text: "Earning" }
        ]
    }

    function test_a_narrow_lane_names_a_stage_before_and_after(data) {
        narrow.currentIndex = data.index
        waitForRendering(narrow)
        const texts = verifyApart(narrow)
        const shown = texts.filter(t => t.text === data.text)
        compare(shown.length, 1, data.text + " drawn")
        verify(!narrow.labelItemAt(data.stage).children[1].truncated, "whole, not elided")
        if (data.index === narrow.count)
            verify(texts.some(t => t.stage === data.stage && t.text === "✓"), "with its ✓")
        narrow.currentIndex = 2
    }

    Component {
        id: spyComp
        SignalSpy { signalName: "stageClicked" }
    }

    // A narrow lane that takes taps keeps every label in its own segment, cut
    // to fit, so a tap on what a label reads picks that stage, and names each
    // stage to assistive tech.
    function test_a_narrow_interactive_lane_labels_each_stage_where_it_is_tapped() {
        const spy = createTemporaryObject(spyComp, root, { target: narrow })
        narrow.interactive = true
        narrow.currentIndex = 2
        waitForRendering(narrow)
        const texts = verifyApart(narrow)
        for (let i = 0; i < narrow.count; ++i) {
            const mine = texts.filter(t => t.stage === i && t.text !== "✓")
            compare(mine.length, 1, "stage " + i + " labelled")
            const hit = narrow.hitAreaAt(i)
            for (const t of texts.filter(t => t.stage === i)) {
                verify(t.x >= hit.x - 0.5 && t.x + t.width <= hit.x + hit.width + 0.5,
                       "\"" + t.text + "\" inside stage " + i + "'s tap area")
            }
            compare(hit.Accessible.name, narrow.stages[i].label)
            mouseClick(narrow, mine[0].x + mine[0].width / 2, narrow.height / 2)
            compare(spy.signalArguments[spy.count - 1][0], i, "a tap on its label picks stage " + i)
        }
        narrow.interactive = false
    }

    // In a narrow lane the current stage's label is the one drawn, whole.
    function test_a_narrow_lane_names_the_current_stage() {
        narrow.currentIndex = 4
        waitForRendering(narrow)
        const shown = verifyApart(narrow).filter(function(t) { return t.text === "Waiting for a slot" })
        compare(shown.length, 1, "the current stage's label is drawn")
        verify(!narrow.labelItemAt(4).children[1].truncated, "whole, not elided")
        narrow.currentIndex = 2
    }

    // Completed stages keep their ✓ where the current label leaves room.
    function test_a_narrow_lane_keeps_the_checks_it_has_room_for() {
        narrow.currentIndex = 4
        waitForRendering(narrow)
        verify(narrow.labelItemAt(0).children[0].visible, "the first stage's ✓")
        narrow.currentIndex = 2
    }

    // A lane wide enough draws every label, as before.
    function test_a_wide_lane_draws_every_label() {
        narrow.width = 1200
        narrow.currentIndex = 2
        waitForRendering(narrow)
        const labels = verifyApart(narrow).filter(function(t) { return t.text !== "✓" })
        compare(labels.length, narrow.count)
        narrow.width = 330
    }

    // The stages a narrow lane doesn't draw are still named to assistive tech.
    function test_the_description_names_every_stage() {
        const description = narrow.Accessible.description
        for (let i = 0; i < narrow.count; ++i)
            verify(description.indexOf(narrow.stages[i].label) >= 0, narrow.stages[i].label)
    }

    // ---- Density and touch ----

    function test_touch_makes_an_interactive_lane_touch_tall() {
        ThemeManager.setDensity("touch")
        compare(clickable.implicitHeight, Theme.size.touchTarget)
        compare(lane.implicitHeight, Theme.controls.stageLane.height)
    }

    function test_desktop_interactive_lane_keeps_its_height() {
        compare(clickable.implicitHeight, Theme.controls.stageLane.height)
    }
}
