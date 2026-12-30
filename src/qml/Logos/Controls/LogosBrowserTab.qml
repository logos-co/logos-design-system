import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls
import Logos.Icons

// LogosBrowserTab — one open thing in a LogosBrowserTabBar, such as an app or
// a document: its icon, its title and an × that closes it.
//
// It asks and the app decides: a click doesn't make it the current tab, and
// the × doesn't remove it.
//
// Public API:
//     text              the title, elided at its end, or left out beside the
//                       icon where hardly a letter fits; a tooltip then shows it
//     iconSource        URL of the icon before the title (default: none)
//     iconColor         tints the icon, for a glyph such as LogosIcons.settings
//                       (default: transparent, the icon's own colours)
//     current           this is the tab in front (default false). The app sets
//                       it, on one tab of a bar or on none
//     closable          has the × (default true)
//     enabled           false dims its icon, title and ×
//     clicked()         the user chose this tab, also the current one
//     closeRequested()  the user asked to close it: the ×, a middle click or Delete
//     pressAndHold()    a long press, such as for a menu of the tab. It shows
//                       no tooltip; where nothing handles it, it is a click
//
// Keyboard: Enter and Space click it, Delete asks to close it. A mouse click
// leaves the focus where it is.
//
// Accessibility: a page tab named by its title, selected while `current`; its
// × is a button named "Close <title>".
//
// The current tab has a line along its upper edge and none along its lower one,
// where it runs into the page. In a bar a tab's width is the bar's to set.
//
// Read-only inspection aliases (tests / tooling only):
//     backgroundItem, indicatorItem, focusRingItem, iconItem, labelItem, closeItem
//
// Example: see LogosBrowserTabBar.
AbstractButton {
    id: root

    property url iconSource: ""
    property color iconColor: "transparent"
    property bool current: false
    property bool closable: true

    signal closeRequested()

    readonly property alias backgroundItem: fill
    readonly property alias indicatorItem: indicator
    readonly property alias focusRingItem: focusRing
    readonly property alias iconItem: icon
    readonly property alias labelItem: label
    readonly property alias closeItem: closeButton

    QtObject {
        id: d

        readonly property BrowserTabRow row: root.parent as BrowserTabRow
        // The × takes the hover from the tab under it.
        readonly property bool hovered: root.enabled && (root.hovered || closeButton.hovered)
        readonly property bool tinted: root.iconColor.a > 0
        // One that can't be loaded leaves its place to the title.
        readonly property bool hasIcon: root.iconSource.toString().length > 0
                                        && (tinted ? glyph : artwork).imageItem.status !== Image.Error
        // In a full bar the icon alone says more than an ellipsis beside it.
        readonly property bool hasTitle: !hasIcon || root.availableWidth - Theme.controls.browserTab.iconSize
                                                     - root.spacing >= Theme.controls.browserTab.titleMinWidth
        // Not the whole tab's, which would let the bar show through the current one.
        readonly property real contentOpacity: root.enabled ? 1.0 : 0.4
        // After the title: the ×, else as before it.
        readonly property real endPadding: root.closable ? Theme.controls.browserTab.closeTarget
                                                         : Theme.controls.browserTab.paddingX

        // The title to show in a tooltip, while the pointer rests on the tab.
        readonly property string wantedTip: root.hovered && !tipDone ? tip.text : ""
        // A press puts it away until the pointer comes back: a click, a menu or
        // a drag follows.
        property bool tipDone: false
        onWantedTipChanged: {
            if (row)
                row.toolTipWanted(root, wantedTip)
        }

        // AbstractButton has a click() of its own only from Qt 6.8 on.
        function click() {
            if (root.enabled)
                root.clicked()
        }

        function close() {
            if (root.closable)
                root.closeRequested()
        }
    }

    implicitWidth: Theme.controls.browserTab.maxWidth
    implicitHeight: Theme.controls.browserTab.height
    width: d.row ? d.row.tabWidth : implicitWidth

    // The gap to the next tab is part of this one, so no click falls between.
    leftInset: mirrored ? Theme.controls.browserTab.gap : 0
    rightInset: mirrored ? 0 : Theme.controls.browserTab.gap
    leftPadding: leftInset + (mirrored ? d.endPadding : Theme.controls.browserTab.paddingX)
    rightPadding: rightInset + (mirrored ? Theme.controls.browserTab.paddingX : d.endPadding)
    spacing: Theme.controls.browserTab.spacing

    font.family: Theme.typography.publicSans
    font.pixelSize: Theme.typography.primaryText
    font.weight: Theme.typography.weightRegular

    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    activeFocusOnTab: !d.row || d.row.tabStop === root

    Accessible.role: Accessible.PageTab
    Accessible.name: text
    Accessible.selectable: true
    Accessible.selected: current
    Accessible.onPressAction: d.click()

    onActiveFocusChanged: {
        if (activeFocus && d.row)
            d.row.focusMoved(root)
    }
    onHoveredChanged: {
        if (!hovered)
            d.tipDone = press.active
    }

    // A key held down counts once: Delete goes on to the next tab, which would
    // close too.
    Keys.onSpacePressed: event => event.accepted = event.isAutoRepeat
    Keys.onReleased: event => event.accepted = event.isAutoRepeat
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) d.click() }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) d.click() }
    Keys.onDeletePressed: event => {
        // With a modifier it is the app's, as the row's keys are.
        event.accepted = !(event.modifiers & ~Qt.KeypadModifier)
        if (!event.accepted || event.isAutoRepeat)
            return
        if (closable && d.row)
            d.row.closeFromKeyboard(root)
        else
            d.close()
    }

    // Not a TapHandler, to which a finger's tap is a click of any button.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.MiddleButton
        onClicked: d.close()
    }

    PointHandler {
        id: press
        acceptedButtons: Qt.AllButtons
        onActiveChanged: d.tipDone = active || root.hovered
    }

    HoverHandler {
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    LogosToolTip {
        id: tip
        text: label.truncated || !d.hasTitle ? root.text : ""
        visible: d.wantedTip.length > 0 && (!d.row || d.row.showToolTips)
    }

    background: Item {
        LogosSurface {
            id: fill
            anchors.fill: parent
            // Only the current tab covers the bar's lower line.
            anchors.bottomMargin: root.current ? 0 : Theme.size.borderWidth
            // The current tab is part of the page under it, its gradient too.
            slot: root.current ? "background" : ""
            followsPage: true
            color: root.current ? Theme.controls.browserTab.backgroundCurrent
                 : d.hovered ? Theme.controls.browserTab.backgroundHover : "transparent"
        }

        Rectangle {
            id: indicator
            width: parent.width
            height: Theme.controls.browserTab.indicatorHeight
            visible: root.current
            color: Theme.controls.browserTab.indicator
        }

        // Apart from the indicator, so the two don't read as one thick line.
        Rectangle {
            id: focusRing
            anchors.fill: parent
            anchors.margins: Theme.size.focusWidth
            anchors.topMargin: Theme.controls.browserTab.indicatorHeight + Theme.size.focusWidth
            visible: root.visualFocus
            color: "transparent"
            border.width: Theme.size.focusWidth
            border.color: Theme.controls.browserTab.borderFocus
        }
    }

    contentItem: RowLayout {
        spacing: root.spacing
        opacity: d.contentOpacity

        Item {
            id: icon
            visible: d.hasIcon
            implicitWidth: Theme.controls.browserTab.iconSize
            implicitHeight: Theme.controls.browserTab.iconSize

            LogosArtwork {
                id: artwork
                anchors.fill: parent
                visible: !d.tinted
                source: d.tinted ? "" : root.iconSource
                fillMode: Image.PreserveAspectFit
            }

            LogosIcon {
                id: glyph
                anchors.fill: parent
                visible: d.tinted
                source: d.tinted ? root.iconSource : ""
                color: root.iconColor
                // Exactly the tint, whatever the file's own colour.
                contrast: -1
                brightness: 0.5
            }
        }

        LogosText {
            id: label
            Layout.fillWidth: true
            visible: d.hasTitle
            text: root.text
            font: root.font
            elide: Text.ElideRight
            maximumLineCount: 1
            // Said, so that it mirrors.
            horizontalAlignment: Text.AlignLeft
            color: root.current ? Theme.controls.browserTab.textCurrent : Theme.controls.browserTab.text
        }
    }

    // Not a LogosIconButton, which takes the focus when pressed.
    AbstractButton {
        id: closeButton

        readonly property alias iconItem: closeIcon
        readonly property alias fillItem: closeFill

        anchors.right: parent.right
        anchors.rightMargin: Theme.controls.browserTab.gap
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.controls.browserTab.closeTarget
        height: width
        visible: root.closable
        opacity: d.contentOpacity
        hoverEnabled: true
        // The row is one Tab stop; Delete closes.
        focusPolicy: Qt.NoFocus

        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Close %1").arg(root.text)

        onClicked: d.close()

        background: Item {
            Rectangle {
                id: closeFill
                anchors.centerIn: parent
                width: Theme.controls.browserTab.closeSize
                height: width
                radius: Theme.spacing.radiusSmall
                color: closeButton.hovered ? Theme.controls.browserTab.backgroundHover : "transparent"
            }
        }

        contentItem: Item {
            LogosIcon {
                id: closeIcon
                anchors.centerIn: parent
                width: Theme.controls.browserTab.closeSize
                height: width
                source: LogosIcons.close
                color: closeButton.hovered ? Theme.controls.browserTab.textHover
                                           : Theme.controls.browserTab.text
            }
        }
    }
}
