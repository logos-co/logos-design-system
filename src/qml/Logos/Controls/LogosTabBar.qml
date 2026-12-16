import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Icons

// Themed TabBar that owns a sliding indicator beneath the active tab.
//
// Public API:
//     indicatorColor      color of the selected underline (default: Theme.controls.tab.indicator)
//     indicatorHeight     pixel height of the underline (default: 3)
//     animationDuration   slide duration in ms (default: 200)
//     trackColor          full-width baseline under all tabs
//                         (default: Theme.controls.tab.track)
//     edgeColor           the colour under the bar, which the scroll arrows
//                         fade from (default: Theme.palette.background)
//
// Use with LogosTabButton.
//
// Its implicit width is its tabs' implicit widths and the spacing between
// them. It shares its width out equally among them, as Qt's TabBar does,
// while every tab fits an equal share. When one doesn't, a tab that would be
// cut takes its implicit width plus an equal part of what is left, so no
// label is cut; when even that is wider than the bar, the bar scrolls,
// keeping the current tab in view. While tabs are out of view on a side, a ‹
// or › at that end says so, and a tap on it scrolls that way by most of the
// bar; it doesn't change the current tab. The bar sizes only the tabs Qt
// sizes: a tab given a width of its own, assigned or bound, keeps it, and the
// bar counts it at its implicit width, so give such a bar a width too.
//
// Example:
//     LogosTabBar {
//         id: bar
//         Layout.fillWidth: true
//         LogosTabButton { text: qsTr("Files");  iconSource: "qrc:/icons/files.svg"  }
//         LogosTabButton { text: qsTr("Images"); iconSource: "qrc:/icons/images.svg" }
//         LogosTabButton { text: qsTr("Videos") }
//     }
//
//     StackLayout {
//         Layout.fillWidth: true
//         Layout.fillHeight: true
//         currentIndex: bar.currentIndex
//
//         FilesView  {}
//         ImagesView {}
//         VideosView {}
//     }
TabBar {
    id: root

    property color indicatorColor: Theme.controls.tab.indicator
    property int indicatorHeight: Theme.controls.tabBar.indicatorHeight
    property int animationDuration: 200
    property color trackColor: Theme.controls.tab.track
    property color edgeColor: Theme.palette.background

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias indicatorItem: indicator
    readonly property alias trackItem: track
    // leftItem and rightItem: the ‹ and the ›.
    readonly property alias scrollArrowsItem: arrows

    // Qt's TabBar doesn't measure its tabs again when its spacing changes, so
    // a spacing bound to a token, which settles once the tabs are in, left a
    // stale width that Qt corrected while laying the bar out: a binding loop
    // on implicitWidth. On Qt 6.7 nothing but its own measure avoids that,
    // and QML can't tell a tab's own width from the one Qt lays it out at.
    contentWidth: d.tabsWidth

    QtObject {
        id: d
        readonly property real tabsWidth: {
            const tabs = root.contentChildren
            let width = 0
            for (let i = 0; i < tabs.length; ++i)
                width += tabs[i].implicitWidth
            return width + Math.max(0, tabs.length - 1) * root.spacing
        }
        readonly property real widest: {
            const tabs = root.contentChildren
            let widest = 0
            for (let i = 0; i < tabs.length; ++i)
                widest = Math.max(widest, tabs[i].implicitWidth)
            return widest
        }

        // What Qt gives each tab: an equal share of the bar.
        readonly property real share: root.contentChildren.length > 0
            ? (root.availableWidth - Math.max(0, root.contentChildren.length - 1) * root.spacing)
              / root.contentChildren.length
            : 0
        // An equal share would cut a label.
        readonly property bool crowded: root.availableWidth > 0 && share < widest - 0.5
        // Once every tab has its implicit width, what is left for each.
        readonly property real slack: root.contentChildren.length > 0
            ? Math.max(0, root.availableWidth - tabsWidth) / root.contentChildren.length
            : 0

        // The tabs laid out narrower than their label, by index.
        readonly property string squeezed: {
            const tabs = root.contentChildren
            const out = []
            for (let i = 0; i < tabs.length; ++i) {
                if (tabs[i].width < tabs[i].implicitWidth - 0.5)
                    out.push(i)
            }
            return out.join(",")
        }

        // The tabs this bar has given a width; never one with its own.
        property var sized: []

        // A plain loop: Array.prototype.indexOf misses items of a QML list.
        function contains(list, item) {
            for (let i = 0; i < list.length; ++i) {
                if (list[i] === item)
                    return true
            }
            return false
        }

        // At once, before whatever holds a tab next can size it. A destroyed
        // tab reads as null.
        function releaseGone() {
            const tabs = root.contentChildren
            const kept = []
            for (let i = 0; i < sized.length; ++i) {
                const tab = sized[i]
                if (contains(tabs, tab))
                    kept.push(tab)
                else if (tab)
                    tab.width = undefined
            }
            sized = kept
        }

        function size() {
            const tabs = root.contentChildren
            const kept = []
            for (let i = 0; i < sized.length; ++i) {
                if (crowded)
                    kept.push(sized[i])
                else
                    sized[i].width = undefined
            }
            if (crowded) {
                for (let i = 0; i < tabs.length; ++i) {
                    const tab = tabs[i]
                    if (contains(kept, tab) || ItemSizing.hasOwnWidth(tab)
                            || tab.width >= tab.implicitWidth - 0.5)
                        continue
                    tab.width = Qt.binding(function() { return tab.implicitWidth + d.slack })
                    kept.push(tab)
                }
            }
            sized = kept

            // The view stays where it was while the tabs change width under
            // it, which can leave the current tab out of view.
            const view = root.contentItem
            if (view && view.positionViewAtIndex) {
                view.forceLayout()
                if (crowded)
                    reveal(root.currentIndex)
                else
                    view.positionViewAtBeginning()
            }
        }

        // What the ‹ and › cover of the tabs, their fades with them.
        readonly property real inset: leftArrow.cover

        // Scrolls the tab clear of the arrows, or, when it is wider than the
        // room between them, its start.
        function reveal(index) {
            const view = root.contentItem
            const tab = root.itemAt(index)
            if (!view || !tab)
                return
            const start = view.originX
            const end = view.originX + Math.max(0, view.contentWidth - view.width)
            let x = view.contentX
            if (tab.x + tab.width > x + view.width - (x < end - 0.5 ? inset : 0))
                x = tab.x + tab.width - view.width + inset
            if (tab.x < x + (x > start + 0.5 ? inset : 0))
                x = tab.x - inset
            scroll.stop()
            view.contentX = Math.max(start, Math.min(end, x))
        }

        // How far the tabs reach out of view on each side.
        readonly property real hiddenLeft: crowded && root.contentItem
            ? root.contentItem.contentX - root.contentItem.originX : 0
        readonly property real hiddenRight: crowded && root.contentItem
            ? root.contentItem.originX + root.contentItem.contentWidth
              - root.contentItem.contentX - root.contentItem.width : 0

        // By most of the bar, so a tab cut at the edge comes fully into view.
        function scrollBy(direction) {
            const view = root.contentItem
            const end = view.originX + Math.max(0, view.contentWidth - view.width)
            scroll.to = Math.max(view.originX,
                                 Math.min(end, view.contentX + direction * view.width * 0.75))
            scroll.restart()
        }

        // After the layout pass that changed them: Qt shares out what is left
        // among the tabs it still sizes.
        onCrowdedChanged: resize.restart()
        onSqueezedChanged: resize.restart()
    }

    // Not Qt.callLater: that can run after the bar is gone.
    Timer {
        id: resize
        interval: 0
        onTriggered: d.size()
    }

    onContentChildrenChanged: {
        d.releaseGone()
        resize.restart()
    }
    onCurrentIndexChanged: if (d.crowded) resize.restart()

    // Tabs scrolled out of view stay inside the bar.
    clip: d.crowded

    // Qt's view snaps a tab's edge to its highlight range. When the tabs
    // widen to their labels that scrolled the current tab out of view.
    Binding {
        target: root.contentItem
        property: "snapMode"
        value: ListView.NoSnap
        when: d.crowded
    }

    // The range Qt's view keeps the current tab in, clear of the arrows.
    Binding {
        target: root.contentItem
        property: "preferredHighlightBegin"
        value: d.inset
        when: d.crowded
    }
    Binding {
        target: root.contentItem
        property: "preferredHighlightEnd"
        value: root.contentItem ? root.contentItem.width - d.inset : 0
        when: d.crowded
    }

    NumberAnimation {
        id: scroll
        target: root.contentItem
        property: "contentX"
        duration: root.animationDuration
        easing.type: Easing.OutCubic
    }

    // ‹ and › over the ends while tabs are out of view there. Not one of the
    // tabs: a property's object, which a Container doesn't take as content.
    readonly property Item _scrollArrows: Item {
        id: arrows
        parent: root
        anchors.fill: parent
        z: 2

        readonly property alias leftItem: leftArrow
        readonly property alias rightItem: rightArrow

        component Arrow: LogosIconButton {
            id: arrow
            // The end of the bar it sits at: true for the right one.
            property bool atEnd: false
            // How far in from its end of the bar it and its fade reach.
            readonly property real cover: width + Theme.spacing.large

            anchors.verticalCenter: parent.verticalCenter
            flat: true
            size: Math.min(Theme.controls.iconButton.size, root.height)
            // The tab bar already moves between tabs from the keyboard.
            focusPolicy: Qt.NoFocus
            activeFocusOnTab: false

            // Fades the tabs it covers into the bar's edge, so it reads as
            // the edge rather than as one more tab.
            Rectangle {
                z: -1
                anchors.verticalCenter: parent.verticalCenter
                height: root.height
                width: arrow.cover
                x: arrow.atEnd ? arrow.width - width : 0
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0.0
                        color: arrow.atEnd ? Qt.rgba(root.edgeColor.r, root.edgeColor.g, root.edgeColor.b, 0)
                                           : root.edgeColor
                    }
                    GradientStop {
                        position: arrow.atEnd ? 0.4 : 0.6
                        color: root.edgeColor
                    }
                    GradientStop {
                        position: 1.0
                        color: arrow.atEnd ? root.edgeColor
                                           : Qt.rgba(root.edgeColor.r, root.edgeColor.g, root.edgeColor.b, 0)
                    }
                }
            }
        }

        Arrow {
            id: leftArrow
            anchors.left: parent.left
            visible: d.hiddenLeft > 0.5
            iconSource: LogosIcons.arrowLeft
            Accessible.name: qsTr("Scroll tabs left")
            onClicked: d.scrollBy(-1)
        }

        Arrow {
            id: rightArrow
            anchors.right: parent.right
            atEnd: true
            visible: d.hiddenRight > 0.5
            iconSource: LogosIcons.arrowRight
            Accessible.name: qsTr("Scroll tabs right")
            onClicked: d.scrollBy(1)
        }
    }

    background: Item {
        clip: true

        // Low-opacity baseline under every tab; selected segment uses indicatorColor.
        Rectangle {
            id: track
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Math.max(1, Math.round(root.indicatorHeight / 3))
            color: root.trackColor
        }

        Rectangle {
            id: indicator

            z: 1
            height: root.indicatorHeight
            color: root.indicatorColor
            radius: height / 2
            y: parent.height - height
            x: 0
            width: 0

            property bool ready: true
            visible: ready

            // Not while the tabs scroll, or the line trails the tab it is under.
            readonly property bool scrolling: (!!root.contentItem && root.contentItem.moving === true)
                                              || scroll.running

            Behavior on x {
                enabled: indicator.ready && !indicator.scrolling
                NumberAnimation { duration: root.animationDuration; easing.type: Easing.OutCubic }
            }
            Behavior on width {
                enabled: indicator.ready && !indicator.scrolling
                NumberAnimation { duration: root.animationDuration; easing.type: Easing.OutCubic }
            }

            function refresh() {
                if (!root.currentItem || root.currentItem.width <= 0)
                    return
                const p = root.currentItem.mapToItem(root, 0, 0)
                indicator.x = p.x
                indicator.width = root.currentItem.width
            }
        }
    }

    onCurrentItemChanged: indicator.refresh()
    onWidthChanged: indicator.refresh()
    onVisibleChanged: if (visible) Qt.callLater(indicator.refresh)
    Component.onCompleted: Qt.callLater(indicator.refresh)

    Connections {
        target: root.currentItem
        ignoreUnknownSignals: true
        function onXChanged() { indicator.refresh() }
        function onWidthChanged() { indicator.refresh() }
    }

    Connections {
        target: root.contentItem
        ignoreUnknownSignals: true
        function onContentXChanged() { indicator.refresh() }
        function onWidthChanged() { indicator.refresh() }
    }
}
