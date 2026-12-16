import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

// LogosSegmentedControl — one choice out of two to four, as a row of equal
// segments in a pill; the chosen one sits on a raised pill that slides to it.
// For a mode inside a form or a panel, such as a transfer's type or a
// bridge's direction. To switch between pages use LogosTabBar.
//
// Public API:
//     model              the options: a list of strings, or of objects with
//                        `text` and, optionally, `enabled: false`
//     currentIndex       the chosen option (default 0; -1 for none). The app
//                        owns it: the control never writes it, so a binding
//                        such as `currentIndex: bridge.toL1 ? 0 : 1` holds
//     activated(index)   the user chose an option, by a tap, a click or a key,
//                        also the one already chosen. The app moves the choice
//                        here, by updating its state or currentIndex, and may
//                        refuse it by doing nothing; not emitted when
//                        currentIndex is set from outside
//     count              the number of options (read-only)
//     currentText        the chosen option's text (read-only)
//     textAt(index)      an option's text
//     pillColor          fill of the chosen segment (default Theme.controls.segmented.backgroundChecked)
//     containerColor     fill behind the segments (default Theme.controls.segmented.background)
//     borderColor        the container's outline (default Theme.controls.segmented.border)
//     animationDuration  the pill's slide, in ms (default 200)
//
// Keyboard: one Tab stop, and a click focuses it too, so the keys work after
// one. Left and Right (Up and Down too) ask for the previous or next option
// that is enabled, Home and End the first and the last; each emits
// activated(). A mirrored layout swaps Left and Right.
//
// Accessibility: a group of radio buttons, one a segment, each named by its
// text. Name the group for what it chooses, e.g.
// `Accessible.name: qsTr("Bridge direction")`; it has no name by default.
//
// The segments share the width equally and fill it, so give it a width
// (Layout.fillWidth). Its implicit width fits every label in an equal share.
// A label longer than its share is elided; its full text stays the
// segment's accessible name. Each segment is the control's full height,
// which is Theme.size.touchTarget or more where targets are touch-sized, and
// is at least as wide.
//
// The content item holds the pill and the segments over it; replacing it
// replaces both.
//
// Read-only inspection aliases:
//     pillItem, containerItem
//     buttonAt(index)    a segment: an AbstractButton with `labelItem`
//
// Example:
//     LogosSegmentedControl {
//         Layout.fillWidth: true
//         model: [qsTr("LEZ → L1"), qsTr("L1 → LEZ")]
//         currentIndex: bridge.toL1 ? 0 : 1
//         onActivated: index => bridge.toL1 = index === 0
//         Accessible.name: qsTr("Bridge direction")
//     }
//
// Without a state of its own to bind, the app moves it directly:
//     onActivated: index => currentIndex = index
Control {
    id: root

    property var model: []
    property int currentIndex: 0
    property color pillColor: Theme.controls.segmented.backgroundChecked
    property color containerColor: Theme.controls.segmented.background
    property color borderColor: Theme.controls.segmented.border
    property int animationDuration: 200

    readonly property int count: d.length
    readonly property string currentText: textAt(currentIndex)

    signal activated(int index)

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias pillItem: pill
    readonly property alias containerItem: container

    function textAt(index) {
        const option = d.option(index)
        return option ? option.text : ""
    }

    function buttonAt(index) {
        return segments.itemAt(index)
    }

    QtObject {
        id: d

        readonly property int length: {
            const model = root.model
            if (!model)
                return 0
            return typeof model.length === "number" ? model.length : 0
        }

        // { text, enabled } for an option, null past the ends.
        function option(index) {
            const model = root.model
            if (!model || index < 0 || index >= d.length)
                return null
            const value = model[index]
            if (value === null || value === undefined)
                return { text: "", enabled: true }
            if (typeof value === "object")
                return { text: value.text === undefined ? "" : String(value.text),
                         enabled: value.enabled !== false }
            return { text: String(value), enabled: true }
        }

        readonly property real segmentWidth: d.length > 0 ? root.availableWidth / d.length : 0

        // Where a segment starts in the content item, mirrored or not.
        function segmentX(index) {
            const slot = root.mirrored ? d.length - 1 - index : index
            return slot * d.segmentWidth
        }

        // The widest a segment asks for: its label in bold, so choosing it
        // doesn't make it wider.
        readonly property real widestSegment: {
            let widest = 0
            for (let i = 0; i < segments.count; ++i) {
                const segment = segments.itemAt(i)
                if (segment)
                    widest = Math.max(widest, segment.implicitWidth)
            }
            return widest
        }

        // The pill slides when the choice changes, not while the control is
        // resized.
        property bool sliding: false

        // Asks for an option; the app decides. Never writes currentIndex,
        // which would replace the app's binding.
        function choose(index) {
            const option = d.option(index)
            if (!option || !option.enabled || !root.enabled)
                return
            root.activated(index)
        }

        // The next option that is enabled, `step` away; -1 when there is none.
        function next(from, step) {
            for (let i = from + step; i >= 0 && i < d.length; i += step) {
                const option = d.option(i)
                if (option && option.enabled)
                    return i
            }
            return -1
        }
    }

    onCurrentIndexChanged: {
        d.sliding = true
        slideEnd.restart()
    }

    Timer {
        id: slideEnd
        interval: root.animationDuration
        onTriggered: d.sliding = false
    }

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            d.widestSegment * d.length + leftPadding + rightPadding)
    implicitHeight: Theme.controls.segmented.height

    padding: 0
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: true

    font.family: Theme.typography.publicSans
    font.pixelSize: Theme.typography.primaryText
    font.weight: Theme.typography.weightMedium

    Accessible.role: Accessible.Grouping

    Keys.onPressed: function(event) {
        let target = -2
        const back = root.mirrored ? Qt.Key_Right : Qt.Key_Left
        const forward = root.mirrored ? Qt.Key_Left : Qt.Key_Right
        if (event.key === back || event.key === Qt.Key_Up)
            target = d.next(root.currentIndex < 0 ? d.length : root.currentIndex, -1)
        else if (event.key === forward || event.key === Qt.Key_Down)
            target = d.next(root.currentIndex, 1)
        else if (event.key === Qt.Key_Home)
            target = d.next(-1, 1)
        else if (event.key === Qt.Key_End)
            target = d.next(d.length, -1)
        else
            return
        event.accepted = true
        if (target >= 0)
            d.choose(target)
    }

    background: Rectangle {
        id: container
        radius: Theme.controls.segmented.radius
        color: root.containerColor
        // With none chosen the outline is the focus ring, however thin the theme makes it.
        border.width: root.visualFocus && root.currentIndex < 0
                      ? Math.max(Theme.controls.segmented.borderWidth, Theme.size.borderWidth)
                      : Theme.controls.segmented.borderWidth
        border.color: root.visualFocus && root.currentIndex < 0 ? Theme.controls.segmented.borderFocus
                                                                : root.borderColor
    }

    contentItem: Item {
        // Under the segments, so it is drawn first.
        Rectangle {
            id: pill

            readonly property int inset: Theme.controls.segmented.inset

            visible: root.currentIndex >= 0 && root.currentIndex < d.length
            x: d.segmentX(Math.max(0, root.currentIndex)) + inset
            y: inset
            width: Math.max(0, d.segmentWidth - 2 * inset)
            height: Math.max(0, parent.height - 2 * inset)
            radius: Theme.controls.segmented.radius
            color: root.pillColor
            border.width: root.visualFocus ? Theme.size.focusWidth : 0
            border.color: Theme.controls.segmented.borderFocus

            Behavior on x {
                enabled: d.sliding && root.animationDuration > 0
                NumberAnimation { duration: root.animationDuration; easing.type: Easing.OutCubic }
            }
        }

        Repeater {
            id: segments
            model: d.length

            // Not a LogosTabButton: the control is one Tab stop and a radio
            // group to assistive technology, not a row of tabs.
            AbstractButton {
                id: segment

                required property int index
                readonly property var option: d.option(index) || { text: "", enabled: true }
                readonly property bool chosen: index === root.currentIndex

                readonly property alias labelItem: label

                x: d.segmentX(index)
                width: d.segmentWidth
                height: parent.height

                implicitWidth: Math.max(boldLabel.width + leftPadding + rightPadding,
                                        Theme.touch ? Theme.size.touchTarget : 0)
                implicitHeight: Theme.controls.segmented.height
                leftPadding: Theme.controls.segmented.paddingX
                rightPadding: Theme.controls.segmented.paddingX

                enabled: root.enabled && option.enabled
                focusPolicy: Qt.NoFocus
                hoverEnabled: true
                text: option.text
                font: root.font

                Accessible.role: Accessible.RadioButton
                Accessible.name: option.text
                Accessible.checkable: true
                Accessible.checked: chosen

                // Takes focus like LogosTabButton and LogosRadioButton, so the
                // keys work after a click. A mouse reason draws no focus ring.
                onPressed: if (root.focusPolicy & Qt.ClickFocus)
                               root.forceActiveFocus(Qt.MouseFocusReason)
                onClicked: d.choose(index)

                TextMetrics {
                    id: boldLabel
                    font.family: root.font.family
                    font.pixelSize: root.font.pixelSize
                    font.weight: Theme.typography.weightBold
                    text: segment.option.text
                }

                background: Item {}

                contentItem: LogosText {
                    id: label
                    text: segment.option.text
                    font.family: root.font.family
                    font.pixelSize: root.font.pixelSize
                    font.weight: segment.chosen ? Theme.typography.weightBold : root.font.weight
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    color: !segment.enabled ? Theme.palette.textMuted
                         : segment.chosen ? Theme.controls.segmented.textChecked
                         : segment.hovered ? Theme.controls.segmented.textHover
                         : Theme.controls.segmented.text
                }

                HoverHandler {
                    cursorShape: segment.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
            }
        }
    }
}
