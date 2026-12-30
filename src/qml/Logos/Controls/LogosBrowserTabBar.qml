import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls
import Logos.Icons

// LogosBrowserTabBar — a row of LogosBrowserTabs and a + after the last, as at
// the top of a web browser: for things the user opens and closes. To switch
// between the fixed sections of a page use LogosTabBar.
//
// It asks and the app decides: the bar never adds or removes a tab, and never
// changes which one is current. The app does, in its model, and may refuse by
// doing nothing.
//
// Public API:
//     tabs                     the LogosBrowserTabs, declared inside it or by a
//                              Repeater (default property)
//     newTabRequested()        the user pressed the +
//     showToolTips             draws its tooltips itself: a title cut off, and
//                              what the + does (default true). False for a bar
//                              in a view too low for them, which then asks
//     toolTipRequested(text, item)  with showToolTips false: show `text` beside
//                              `item`, a tab or the +, or with no text and a
//                              null item hide it. At once, any delay is yours
//
// The tabs share its width equally, each between Theme.controls.browserTab's
// minWidth and maxWidth. When they don't fit at the least, the bar scrolls,
// keeping the current tab in view: with the wheel, a finger, or the ‹ and ›
// that show while there is more on that side. The + always stays in view.
//
// Give the Repeater a model with rows, such as a ListModel. Replacing an array
// makes every tab anew, which loses the focus and the place scrolled to.
//
// Keyboard: the tabs are one Tab stop, at the current one, and the + the next.
// Left and Right move the focus between tabs, Home and End to the first and
// last, without choosing one; LogosBrowserTab has the keys that do. After
// Delete closes a tab, the one that takes its place has the focus.
//
// Accessibility: a list of page tabs. Name it for what it holds, e.g.
// `Accessible.name: qsTr("Open apps")`; it has no name by default.
//
// The bar's own background reaches as far as the bar does; leftPadding and
// rightPadding leave room in it, such as for a window's buttons. Its lower line
// stops at the current tab, which is part of the page under it: put the page
// right under the bar.
//
// Read-only inspection aliases (tests / tooling only):
//     newTabItem, scrollLeftItem, scrollRightItem, viewItem, lineItem
//
// Example:
//     LogosBrowserTabBar {
//         Layout.fillWidth: true
//         Accessible.name: qsTr("Open apps")
//         onNewTabRequested: shell.openHome()
//
//         Repeater {
//             model: openApps
//             LogosBrowserTab {
//                 required property string name
//                 required property string title
//                 text: title
//                 current: shell.appInFront === name
//                 onClicked: shell.bringToFront(name)
//                 onCloseRequested: shell.close(name)
//             }
//         }
//     }
Control {
    id: root

    default property alias tabs: row.data

    property bool showToolTips: true

    signal newTabRequested()
    signal toolTipRequested(string text, Item item)

    readonly property alias newTabItem: newTab
    readonly property alias scrollLeftItem: leftArrow
    readonly property alias scrollRightItem: rightArrow
    readonly property alias viewItem: view
    readonly property alias lineItem: line

    QtObject {
        id: d

        readonly property real hiddenLeft: row.crowded ? view.contentX : 0
        readonly property real hiddenRight: row.crowded ? row.tabsWidth - view.width - view.contentX : 0

        // The last tab to come to the front or take the focus stays in view as
        // others come and go, until the user scrolls.
        property Item kept: null
        property bool scrolledAway: false

        // What the app was asked to show a tooltip for.
        property Item tipped: null

        function toolTip(item, text) {
            if (text.length > 0 ? root.showToolTips : item !== tipped)
                return
            tipped = text.length > 0 ? item : null
            root.toolTipRequested(text, tipped)
        }

        // The tabs move and it would stay behind, or the bar shows its own now.
        function hideToolTip() {
            if (tipped)
                toolTip(tipped, "")
        }

        function keep(tab) {
            kept = tab
            scrolledAway = false
            settle.restart()
        }

        function leave() {
            scroll.stop()
            scrolledAway = true
        }

        function scrollTo(x) {
            scroll.stop()
            scroll.to = Math.max(0, Math.min(row.tabsWidth - view.width, x))
            if (scroll.to !== view.contentX)
                scroll.start()
        }

        function scrollBy(distance) {
            leave()
            scrollTo(view.contentX + distance)
        }

        // The kept tab clear of the arrows, and nothing past the last tab, where
        // a scroll that began with more of them would end.
        function reveal() {
            row.forceLayout()
            let x = scroll.running ? scroll.to : view.contentX
            const tab = scrolledAway ? null : row.tabs.includes(kept) ? kept : row.currentTab
            if (tab) {
                const left = tab.x - (tab.x > 0 ? leftArrow.cover : 0)
                const right = tab.x + tab.width - view.width
                              + (tab.x + tab.width < row.tabsWidth ? rightArrow.cover : 0)
                x = Math.min(left, Math.max(right, x))
            }
            scrollTo(x)
        }
    }

    // Once the tabs are in their places, and not Qt.callLater, which can run
    // after the bar is gone.
    Timer {
        id: settle
        interval: 0
        onTriggered: d.reveal()
    }

    implicitWidth: row.tabs.length * Theme.controls.browserTab.maxWidth + newTab.width + newTab.anchors.leftMargin
                   + leftPadding + rightPadding
    implicitHeight: Theme.controls.browserTab.height + topPadding

    padding: 0
    topPadding: Theme.controls.browserTabBar.paddingTop
    leftPadding: Theme.controls.browserTabBar.paddingX
    rightPadding: Theme.controls.browserTabBar.paddingX

    Accessible.role: Accessible.PageTabList

    onShowToolTipsChanged: d.hideToolTip()
    onMirroredChanged: settle.restart()

    background: Rectangle {
        color: Theme.controls.browserTab.background

        Rectangle {
            id: line
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Theme.size.borderWidth
            color: Theme.controls.browserTab.border
        }
    }

    contentItem: Item {
        Flickable {
            id: view
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            width: Math.min(row.tabsWidth, row.available)
            height: Theme.controls.browserTab.height
            contentWidth: row.tabsWidth
            contentHeight: height
            boundsBehavior: Flickable.StopAtBounds
            // Or the tabs' edges are blurred between two pixels.
            pixelAligned: true
            clip: row.crowded

            onXChanged: d.hideToolTip()
            onWidthChanged: {
                d.hideToolTip()
                settle.restart()
            }
            onMovementStarted: d.leave()
            onContentXChanged: d.hideToolTip()

            BrowserTabRow {
                id: row
                available: root.availableWidth - newTab.width - newTab.anchors.leftMargin
                showToolTips: root.showToolTips
                onTabsChanged: {
                    d.hideToolTip()
                    settle.restart()
                }
                onCurrentTabChanged: d.keep(currentTab)
                onFocusMoved: tab => d.keep(tab)
                onToolTipWanted: (tab, text) => d.toolTip(tab, text)
            }
        }

        // Over the tabs, but off the bar's lower line, which the fades would hide.
        Item {
            anchors.fill: view
            anchors.bottomMargin: Theme.size.borderWidth

            WheelHandler {
                enabled: row.crowded
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    d.leave()
                    view.contentX = Math.max(0, Math.min(row.tabsWidth - view.width,
                                                         view.contentX - event.angleDelta.y))
                }
            }

            TabScrollArrow {
                id: leftArrow
                anchors.left: parent.left
                visible: d.hiddenLeft > 0.5
                edgeColor: Theme.controls.browserTab.background
                iconSource: LogosIcons.arrowLeft
                Accessible.name: qsTr("Scroll tabs left")
                onClicked: d.scrollBy(-view.width * 0.75)
            }

            TabScrollArrow {
                id: rightArrow
                anchors.right: parent.right
                atEnd: true
                visible: d.hiddenRight > 0.5
                edgeColor: Theme.controls.browserTab.background
                iconSource: LogosIcons.arrowRight
                Accessible.name: qsTr("Scroll tabs right")
                onClicked: d.scrollBy(view.width * 0.75)
            }
        }

        LogosAbstractButton {
            id: newTab

            readonly property bool lit: hovered || pressed
            // As on a tab, a press puts it away until the pointer comes back.
            property bool tipDone: false
            readonly property bool tipWanted: hovered && !tipDone
            onTipWantedChanged: d.toolTip(newTab, tipWanted ? newTabTip.text : "")
            onPressedChanged: tipDone = pressed || hovered
            onHoveredChanged: {
                if (!hovered)
                    tipDone = pressed
            }

            anchors.left: view.right
            anchors.leftMargin: Theme.spacing.tiny
            anchors.verticalCenter: view.verticalCenter
            width: Theme.controls.browserTabBar.newTabWidth
            height: Theme.controls.browserTabBar.newTabHeight

            Accessible.name: qsTr("New tab")
            opacity: enabled ? 1.0 : 0.4

            onClicked: root.newTabRequested()

            background: Rectangle {
                radius: Theme.spacing.radiusLarge
                color: newTab.lit ? Theme.controls.browserTab.backgroundHover : "transparent"
                border.width: newTab.visualFocus ? Theme.size.focusWidth : 0
                border.color: Theme.controls.browserTab.borderFocus
            }

            contentItem: LogosText {
                text: "+"
                font.pixelSize: Theme.controls.browserTabBar.newTabFontSize
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: newTab.lit ? Theme.controls.browserTab.textHover : Theme.controls.browserTab.text
            }

            LogosToolTip {
                id: newTabTip
                text: newTab.Accessible.name
                visible: newTab.tipWanted && root.showToolTips
                openOnLongPress: root.showToolTips
            }
        }
    }

    NumberAnimation {
        id: scroll
        target: view
        property: "contentX"
        duration: 200
        easing.type: Easing.OutCubic
    }
}
