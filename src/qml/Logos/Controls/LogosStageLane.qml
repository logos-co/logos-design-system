pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

import Logos.Theme
import Logos.Controls

// LogosStageLane — an ordered process drawn as interlocking chevrons, with one
// stage accented at a time.
//
// For a pipeline whose stages are known up front and advance in order: an
// install or sync sequence, an onboarding flow, a node coming up. For a single
// proportion use LogosProgressBar; for free navigation between peers use
// LogosTabBar.
//
// Position is a single index. Stages before `currentIndex` are complete, the
// one at it is in progress, the rest are ahead — so the lane is monotonic by
// construction and a caller cannot describe a stage 3 that is done while
// stage 2 is not.
//
//     currentIndex        -1  nothing started
//                          i  stage i in progress, 0..i-1 complete
//              stages.length  every stage complete
//
// Public API:
//     stages          list of LogosStage. Order is the order drawn
//     currentIndex    the stage in progress (see above). Default -1
//     busy            the current stage is actively working: it pulses and
//                     shows its busyLabel
//     failed          the current stage has failed: it goes red and stops
//                     pulsing
//     interactive     makes stages clickable; emits stageClicked(index). At
//                     touch density an interactive lane is Theme.size.touchTarget
//                     high
//     pulseDuration   length of one busy pulse in ms. Set 0 to disable
//     count           number of stages (read-only)
//     stateAt(index)  LogosStageLane.Pending / Busy / Active / Done / Failed.
//                     Out of range reads as Pending rather than throwing
//
// Signals:
//     stageClicked(int index)   only while `interactive` and the stage is enabled
//
// Read-only inspection accessors (tests / tooling only):
//     chevronsItem, labelsItem, hitAreasItem
//     segmentAt(i) / labelItemAt(i) / hitAreaAt(i) — the rendered items, each
//     carrying what it draws (outline, fillColor, label, stageState)
//
// Chevron geometry and the segment palette are deliberately NOT public. The
// shape is what makes a stage lane recognisable as one, and the five colours
// carry fixed semantics — done, in progress, working, failed, ahead — so
// letting each consumer repaint them would make the same state mean different
// things in different modules. Both come from Theme; change them there.
//
// Green is reserved for the stage actually being worked, not used as decoration
// on everything already passed — completed stages are neutral with a check, so
// the eye lands on where the process currently is.
//
// Narrow lanes: each stage's label sits in its own segment. When any label
// doesn't fit its segment, a lane that only shows progress draws one label,
// centred on its segment and kept inside the lane: the current stage's; before
// the first starts, the first's; once every stage is done, the last's. It
// keeps a check on each completed stage the label leaves room for. An
// interactive lane instead cuts each label to its own segment, so a tap lands
// on the stage it reads, and drops a cut label's check. The labels never
// overlap. Every stage stays named in the lane's accessible description, and
// an interactive lane's stages each by name.
//
// Example:
//     LogosStageLane {
//         currentIndex: 1
//         busy: node.syncing
//         stages: [
//             LogosStage { label: qsTr("Started") },
//             LogosStage { label: qsTr("Online"); busyLabel: qsTr("Syncing…") },
//             LogosStage { label: qsTr("Earning") }
//         ]
//     }
Item {
    id: root

    enum StageState {
        Pending,
        Busy,
        Active,
        Done,
        Failed
    }

    property list<LogosStage> stages: []
    property int currentIndex: -1
    property bool busy: false
    property bool failed: false
    property bool interactive: false
    property int pulseDuration: 2800

    readonly property int count: stages.length

    signal stageClicked(int index)

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias chevronsItem: chevrons
    readonly property alias labelsItem: labels
    readonly property alias hitAreasItem: hitAreas

    function segmentAt(index) { return shapeRepeater.itemAt(index) }
    function labelItemAt(index) { return labelRepeater.itemAt(index) }
    function hitAreaAt(index) { return hitRepeater.itemAt(index) }

    function stateAt(index) {
        if (index < 0 || index >= root.count)
            return LogosStageLane.Pending
        if (index < root.currentIndex)
            return LogosStageLane.Done
        if (index > root.currentIndex)
            return LogosStageLane.Pending
        if (root.failed)
            return LogosStageLane.Failed
        return root.busy ? LogosStageLane.Busy : LogosStageLane.Active
    }

    implicitHeight: root.interactive && Theme.touch ? Theme.size.touchTarget
                                                    : Theme.controls.stageLane.height
    implicitWidth: Theme.controls.stageLane.width

    Accessible.role: Accessible.ProgressBar
    Accessible.name: (root.currentIndex >= 0 && root.currentIndex < root.count)
                     ? qsTr("Step %1 of %2: %3").arg(root.currentIndex + 1)
                                                .arg(root.count)
                                                .arg(d.labelAt(root.currentIndex))
                     : qsTr("%1 stages").arg(root.count)
    Accessible.description: {
        const names = []
        for (let i = 0; i < root.count; ++i)
            names.push(root.stages[i].label)
        return names.join(", ")
    }

    QtObject {
        id: d

        // Chevron geometry. `notch` is how far the point protrudes and the notch
        // bites in; `gap` is the clearance left between a point and the next
        // notch, so the segments read as separate.
        readonly property real notch: Theme.controls.stageLane.notch
        readonly property real gap: Theme.controls.stageLane.gap
        readonly property real cornerRadius: Theme.controls.stageLane.cornerRadius

        // Segment palette. Fixed semantics, so these follow Theme rather than
        // the consumer.
        readonly property color activeColor: Theme.palette.success
        readonly property color busyColor: Theme.palette.warning
        readonly property color failedColor: Theme.palette.error
        readonly property color doneColor: Theme.palette.surface
        readonly property color pendingColor: Theme.palette.surfaceRecessed

        // Drives the busy pulse. Internal: it is an animation clock, not state
        // a caller sets.
        property real pulse: 0

        // Capped so a short lane cannot carry points deeper than half its
        // height, which would invert the chevrons into bowties.
        readonly property real depth: Math.min(notch, root.height * 0.5)

        // Each chevron overlaps the next by (depth - gap), so the tip ends up
        // `gap` clear of the following notch.
        readonly property real segmentWidth:
            (root.width + (root.count - 1) * (depth - gap)) / Math.max(1, root.count)

        function left(i) { return i * (segmentWidth - depth + gap) }
        function right(i) { return left(i) + segmentWidth }

        // The readable area — between this chevron's notch and its point.
        function labelCentre(i) {
            const l = left(i) + (i > 0 ? depth : 0)
            const r = right(i) - (i < root.count - 1 ? depth : 0)
            return (l + r) / 2
        }
        function labelRoom(i) {
            const l = left(i) + (i > 0 ? depth : 0)
            const r = right(i) - (i < root.count - 1 ? depth : 0)
            return r - l - 2 * Theme.spacing.tiny
        }

        // Some label doesn't fit its segment: draw only the current one, or
        // in an interactive lane, cut each to its segment.
        readonly property bool compact: {
            for (let i = 0; i < labelRepeater.count; ++i) {
                const row = labelRepeater.itemAt(i)
                if (row && !row.fits)
                    return true
            }
            return false
        }

        // The one label a compact lane that only shows progress draws.
        readonly property bool single: compact && !root.interactive
        // Its stage: the current one; before the first starts, the first;
        // once every stage is done, the last.
        readonly property int named: Math.max(0, Math.min(root.count - 1, root.currentIndex))

        // Where that label goes: centred on its segment, kept inside the lane.
        function currentX(i, width) {
            return Math.max(0, Math.min(root.width - width, labelCentre(i) - width / 2))
        }

        // That label would cover a check `width` wide on stage i.
        function covers(i, width) {
            const current = i !== named ? labelRepeater.itemAt(named) : null
            if (!current)
                return false
            const l = labelCentre(i) - width / 2 - Theme.spacing.tiny
            const r = labelCentre(i) + width / 2 + Theme.spacing.tiny
            return r > current.x && l < current.x + current.width
        }

        // Chevron outline for stage `index`, in that segment's own coordinates,
        // as an SVG path. Corners are rounded by pulling back `cornerRadius`
        // along both edges and bridging with a quadratic — at this radius it is
        // indistinguishable from a circular arc, and it rounds the concave
        // notch as readily as the convex point.
        function chevronPath(index) {
            const w = segmentWidth
            const h = root.height
            const dep = depth

            const pts = [[0, 0]]
            if (index === root.count - 1)
                pts.push([w, 0], [w, h])
            else
                pts.push([w - dep, 0], [w, h / 2], [w - dep, h])
            pts.push([0, h])
            // Concave notch, seating the previous chevron's point.
            if (index > 0)
                pts.push([dep, h / 2])

            const n = pts.length
            let out = ""
            for (let i = 0; i < n; i++) {
                const prev = pts[(i - 1 + n) % n]
                const cur = pts[i]
                const next = pts[(i + 1) % n]

                const inLen = Math.hypot(cur[0] - prev[0], cur[1] - prev[1])
                const outLen = Math.hypot(next[0] - cur[0], next[1] - cur[1])
                // A zero-length edge has no direction to pull back along.
                if (inLen === 0 || outLen === 0)
                    continue
                const r = Math.min(cornerRadius, inLen / 2, outLen / 2)

                const from = [cur[0] + (prev[0] - cur[0]) * r / inLen,
                              cur[1] + (prev[1] - cur[1]) * r / inLen]
                const to = [cur[0] + (next[0] - cur[0]) * r / outLen,
                            cur[1] + (next[1] - cur[1]) * r / outLen]

                out += (i === 0 ? "M " : "L ")
                     + from[0].toFixed(2) + "," + from[1].toFixed(2) + " "
                     + "Q " + cur[0].toFixed(2) + "," + cur[1].toFixed(2) + " "
                     + to[0].toFixed(2) + "," + to[1].toFixed(2) + " "
            }
            return out + "Z"
        }

        function labelAt(index) {
            const stage = (index >= 0 && index < root.count) ? root.stages[index] : null
            if (!stage)
                return ""
            return (root.stateAt(index) === LogosStageLane.Busy
                    && stage.busyLabel.length > 0)
                   ? stage.busyLabel : stage.label
        }

        function fillFor(state) {
            switch (state) {
            case LogosStageLane.Failed:
                return Qt.rgba(failedColor.r, failedColor.g, failedColor.b, 0.22)
            case LogosStageLane.Busy:
                return Qt.rgba(busyColor.r, busyColor.g, busyColor.b, 0.14 + 0.14 * pulse)
            case LogosStageLane.Active:
                return Qt.rgba(activeColor.r, activeColor.g, activeColor.b, 0.20)
            case LogosStageLane.Done:
                return doneColor
            default:
                return pendingColor
            }
        }

        function textFor(state) {
            switch (state) {
            case LogosStageLane.Failed: return failedColor
            case LogosStageLane.Busy:   return busyColor
            case LogosStageLane.Active: return activeColor
            case LogosStageLane.Done:   return Theme.palette.textSecondary
            default:                    return Theme.palette.textTertiary
            }
        }
    }

    // Breathes up and back down. A sawtooth (0→1 then a snap to 0) reads as a
    // hard drop from filled to transparent rather than as a pulse.
    SequentialAnimation {
        running: root.busy && !root.failed && root.pulseDuration > 0
        loops: Animation.Infinite

        NumberAnimation {
            target: d; property: "pulse"
            from: 0; to: 1
            duration: root.pulseDuration / 2
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: d; property: "pulse"
            from: 1; to: 0
            duration: root.pulseDuration / 2
            easing.type: Easing.InOutSine
        }

        onRunningChanged: if (!running) d.pulse = 0
    }

    // A Repeater cannot produce ShapePaths directly — ShapePath is not an Item —
    // so each segment is its own Shape, positioned over its own slice of the
    // lane and drawn in local coordinates.
    Item {
        id: chevrons
        anchors.fill: parent

        Repeater {
            id: shapeRepeater
            model: root.stages

            Shape {
                id: segment

                required property int index

                // What this segment is drawing, named on the delegate so
                // segmentAt(i) hands back something readable.
                readonly property string outline: d.chevronPath(index)
                readonly property color fillColor: d.fillFor(root.stateAt(index))

                x: d.left(index)
                y: 0
                width: d.segmentWidth
                height: root.height
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: segment.fillColor
                    strokeWidth: -1

                    PathSvg { path: segment.outline }
                }
            }
        }
    }

    Item {
        id: labels
        anchors.fill: parent

        Repeater {
            id: labelRepeater
            model: root.stages

            Row {
                id: stageRow

                required property int index
                required property LogosStage modelData

                // The text this stage resolved to — `label`, or `busyLabel`
                // while it is the busy one. Named on the delegate so
                // labelItemAt(i) hands back something readable.
                readonly property string label: d.labelAt(index)
                readonly property int stageState: root.stateAt(index)
                readonly property bool named: !d.single || index === d.named

                // Whether its ✓ and label fit the segment, measured as drawn
                // whole whatever is drawn now.
                readonly property bool fits:
                    (stageState === LogosStageLane.Done ? check.implicitWidth + spacing : 0)
                    + labelText.implicitWidth <= d.labelRoom(index)

                spacing: Theme.spacing.tiny
                x: d.single && named ? d.currentX(index, width) : d.labelCentre(index) - width / 2
                y: (root.height - height) / 2

                LogosText {
                    id: check
                    anchors.verticalCenter: parent.verticalCenter
                    visible: stageRow.stageState === LogosStageLane.Done
                             && !(d.single && d.covers(stageRow.index, implicitWidth))
                             // Cut to its segment, the name before the ✓.
                             && !(d.compact && root.interactive && !stageRow.fits)
                    text: "✓"
                    color: d.activeColor
                    font.pixelSize: Theme.typography.secondaryText
                    font.weight: Theme.typography.weightBold
                }

                LogosText {
                    id: labelText
                    anchors.verticalCenter: parent.verticalCenter
                    visible: stageRow.named
                    // Cut to its segment in an interactive lane, to the lane
                    // in one that names a single stage.
                    width: Math.max(0, Math.min(implicitWidth, d.compact && root.interactive
                        ? d.labelRoom(stageRow.index) - (check.visible ? check.implicitWidth + stageRow.spacing : 0)
                        : root.width))
                    elide: Text.ElideRight
                    text: stageRow.label
                    color: d.textFor(stageRow.stageState)
                    font.pixelSize: Theme.typography.secondaryText
                }
            }
        }
    }

    // Hit areas, one per segment. Only created when the lane is interactive, so
    // a display-only lane puts nothing in the way of what is underneath it.
    Item {
        id: hitAreas
        anchors.fill: parent

        Repeater {
            id: hitRepeater
            model: root.interactive ? root.stages : []

            MouseArea {
                id: hit

                required property int index
                required property LogosStage modelData

                x: d.left(index)
                width: d.segmentWidth
                y: 0
                height: root.height
                enabled: hit.modelData.enabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                Accessible.role: Accessible.Button
                Accessible.name: hit.modelData.label
                onClicked: root.stageClicked(hit.index)
            }
        }
    }
}
