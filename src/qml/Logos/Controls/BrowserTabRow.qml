import QtQuick

import Logos.Theme

// Internal. The row of LogosBrowserTabs in a LogosBrowserTabBar: how wide each
// is, which one Tab stops at, and the keys that move between them. A tab reads
// its own part from the row it is in.
Row {
    id: root

    // The width the bar has for its tabs.
    property real available: 0
    // From the number of tabs alone, never from a tab as laid out: that would
    // loop while a Repeater adds or removes some.
    readonly property int tabWidth: Math.max(Theme.controls.browserTab.minWidth,
                                             Math.min(Theme.controls.browserTab.maxWidth,
                                                      Math.floor(available / Math.max(1, tabs.length))))
    readonly property int tabsWidth: tabWidth * tabs.length
    // They don't fit at their least width, and scroll.
    readonly property bool crowded: tabsWidth > available

    // The tabs in the order they show.
    property var tabs: []
    readonly property Item currentTab: tabs.find(tab => tab.current) || null
    readonly property Item focusedTab: tabs.find(tab => tab.activeFocus) || null
    // The row is one Tab stop: where the focus is, else at the current tab, or
    // the first where that one can't take the focus.
    readonly property Item tabStop: focusedTab || (currentTab && currentTab.enabled ? currentTab
                                                   : tabs.find(tab => tab.enabled)) || null

    // The tabs draw their own tooltips.
    property bool showToolTips: true

    // A tab took the focus, which should be in view.
    signal focusMoved(Item tab)
    // The tooltip a tab has now, or none if empty.
    signal toolTipWanted(Item tab, string text)

    // Closed from the keyboard: the next tab gets the focus once it is gone,
    // unless something else has it by then.
    function closeFromKeyboard(tab) {
        d.closing = tabs.indexOf(tab)
        tab.closeRequested()
    }

    QtObject {
        id: d

        readonly property int direction: root.effectiveLayoutDirection === Qt.RightToLeft ? -1 : 1
        property int closing: -1

        function refresh() {
            const found = []
            for (let i = 0; i < root.children.length; ++i) {
                const child = root.children[i]
                // While the bar itself is hidden none is visible: count them all.
                if (!(child instanceof Repeater) && (child.visible || !root.visible))
                    found.push(child)
            }
            const old = root.tabs
            if (found.length === old.length && found.every((tab, i) => tab === old[i]))
                return
            root.tabs = found
            if (closing >= 0 && !found.includes(old[closing]) && focusIsFree() && !focusFrom(closing, 1))
                focusFrom(closing - 1, -1)
            closing = -1
        }

        // A focused item that goes leaves the focus to what it was in.
        function focusIsFree() {
            const focused = root.Window.activeFocusItem
            let item = root
            while (item && item !== focused)
                item = item.parent
            return item === focused
        }

        // To the first tab from `index` on, by `step`, that can take it.
        function focusFrom(index, step) {
            while (root.tabs[index] && !root.tabs[index].enabled)
                index += step
            if (root.tabs[index])
                root.tabs[index].forceActiveFocus(Qt.TabFocusReason)
            return index in root.tabs
        }
    }

    // A tab that comes or goes, at once; a new order, which only the layout
    // tells, before the frame is drawn.
    onChildrenChanged: d.refresh()
    onPositioningComplete: d.refresh()

    Keys.onPressed: function(event) {
        const index = tabs.indexOf(focusedTab)
        // With a modifier they are the app's, such as Alt+Left to go back.
        if (index < 0 || event.modifiers & ~Qt.KeypadModifier)
            return
        if (event.key === Qt.Key_Left)
            d.focusFrom(index - d.direction, -d.direction)
        else if (event.key === Qt.Key_Right)
            d.focusFrom(index + d.direction, d.direction)
        else if (event.key === Qt.Key_Home)
            d.focusFrom(0, 1)
        else if (event.key === Qt.Key_End)
            d.focusFrom(tabs.length - 1, -1)
        else
            return
        event.accepted = true
    }
}
