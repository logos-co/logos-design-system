import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Logos.Theme
import Logos.Icons
import Logos.Controls

// LogosDialog — a modal dialog: a title, a message or your own content, and
// actions on the left and right of its footer.
//
// It places itself in its parent: centred, at preferredWidth but never wider
// than the parent less its page margins. In a phone-wide parent it is a sheet
// across the bottom instead, or with fullPage it fills the parent, for long
// content such as a form. On a phone its actions stack full width with the
// right-hand ones last, where the thumb is. A sheet that closes on a press
// outside also closes, rejected, when dragged down by its handle or title (a
// swipe in the body scrolls it), and shows a handle for it; a full
// page that closes on Escape has a ✕. The body scrolls when the dialog is
// shorter than it; title and actions stay. Setting anchors.centerIn or width
// yourself places it off a phone; on one, the sheet or the page takes over.
// Don't set x or y: it places itself.
// A dialog the app centres measures its window for that, one that places
// itself its parent. On a phone it stays above the on-screen keyboard and clear
// of the safe area, and the field with focus scrolls into view.
//
// Public API:
//     title, message                 the header and the text at the top of the body
//     body                           your own content, below the message; one
//                                    replaced or cleared is taken out
//     leftActions, rightActions      footer buttons; the main ones on the right
//     preferredWidth                 its width when centred (default: its content's)
//     fullPage                       on a phone, fill the parent instead of a sheet
//     borderColor, backgroundColor
// Setting contentItem replaces the scrolling body; prefer body.
//
// Read-only:
//     sheet                          it is a bottom sheet
//     dragToClose                    a sheet that closes when dragged down
//
// Read-only inspection aliases: backgroundItem, headerItem, footerItem,
// messageItem, handleItem, dragAreaItem, closeButtonItem, scrollViewItem.
//
// Example:
//     LogosDialog {
//         id: confirm
//         title: qsTr("Remove repository?")
//         message: qsTr("You can add it again later.")
//         preferredWidth: 420
//         body: LogosCheckbox { text: qsTr("Also remove its packages") }
//         leftActions: [ LogosButton { text: qsTr("Cancel"); onClicked: confirm.close() } ]
//         rightActions: [ LogosButton { text: qsTr("Remove"); onClicked: confirm.accept() } ]
//     }
Dialog {
    id: root

    property string message: ""
    property Item body: null
    property list<Item> leftActions
    property list<Item> rightActions
    property real preferredWidth: implicitWidth
    property bool fullPage: false
    property color borderColor: Theme.controls.dialog.border
    property color backgroundColor: Theme.controls.dialog.background

    readonly property bool sheet: d.phone && !fullPage
    readonly property bool dragToClose: sheet && (closePolicy & Popup.CloseOnPressOutside) !== 0

    // Exposed for inspection (e.g., from tests).
    readonly property alias backgroundItem: bg
    readonly property alias headerItem:     titleLabel
    readonly property alias footerItem:     footerWrap
    readonly property alias messageItem:    messageText
    readonly property alias handleItem:     handle
    readonly property alias dragAreaItem:   dragArea
    readonly property alias closeButtonItem: closeButton
    readonly property alias scrollViewItem: scroller

    QtObject {
        id: d

        // A dialog the app centres goes by its window, whatever it is centred
        // on; one that places itself, by its parent.
        readonly property Item host: root.anchors.centerIn || centredOn ? root.Overlay.overlay : root.parent
        // "parent" or "overlay", the two a popup centres in; "" if it isn't.
        property string centredOn: ""
        // Decided while it shows: an app may still be placing it until then.
        property bool showing: false
        readonly property bool phone: showing && host !== null && Theme.windowClass(host.width) === "phone"
        readonly property real hostHeight: host ? host.height : 0
        // The host's corner in the parent's coordinates, where x and y are.
        readonly property point origin: phone && root.parent && host !== root.parent
                                        && host.width + host.height + root.parent.width >= 0
                                        ? root.parent.mapFromItem(host, 0, 0) : Qt.point(0, 0)
        readonly property bool page: phone && root.fullPage
        readonly property bool hasActions: root.leftActions.length > 0 || root.rightActions.length > 0
        // On a phone: lifted above the keyboard, padded over the safe area.
        readonly property real keyboard: phone ? Theme.keyboardInset(host) : 0
        readonly property real safeArea: phone ? Math.max(0, Theme.bottomInset(host) - keyboard) : 0
        readonly property real notch: page ? Theme.topInset(host) : 0
        onKeyboardChanged: reveal()

        function reveal() {
            if (phone && host && host.Window.window)
                Theme.scrollIntoView(host.Window.window.activeFocusItem, scroller)
        }
        readonly property real margin: root.parent ? Theme.pageMargin(root.parent.width) : 0
        property real offset: 0
        property Item shownBody: null

        readonly property Transition slideIn: Transition {
            NumberAnimation { target: d; property: "offset"; from: root.height; to: 0; duration: 200; easing.type: Easing.OutCubic }
        }
        readonly property Transition slideOut: Transition {
            NumberAnimation { target: d; property: "offset"; to: root.height; duration: 150; easing.type: Easing.InCubic }
        }

        // The footer's grid: the left actions, room, the right ones. A row, or
        // on a phone a stack; never moved between two, as a Row hides for good
        // an item it held hidden once it leaves (Qt culls it).
        readonly property Item gap: Item { Layout.fillWidth: true; visible: !d.phone }
        readonly property var footerItems: {
            const items = []
            for (let i = 0; i < root.leftActions.length; ++i)
                items.push(root.leftActions[i])
            items.push(gap)
            for (let i = 0; i < root.rightActions.length; ++i)
                items.push(root.rightActions[i])
            return items
        }
        onFooterItemsChanged: stretch()

        // Full width in the stack, their own in the row.
        function stretch() {
            for (let i = 0; i < footerItems.length; ++i)
                if (footerItems[i] !== gap)
                    footerItems[i].Layout.fillWidth = phone
        }

        // A Binding wouldn't give the anchor back, so it is set again, live.
        onPhoneChanged: {
            stretch()
            if (phone) {
                root.anchors.centerIn = undefined
            } else if (centredOn === "parent") {
                root.anchors.centerIn = Qt.binding(() => root.parent)
            } else if (centredOn === "overlay") {
                root.anchors.centerIn = Qt.binding(() => root.Overlay.overlay)
            }
        }
    }

    modal: true
    padding: Theme.spacing.large

    // The style's Dialog takes the header's implicit width, but a wrapping
    // title's follows its own width, which follows the dialog's: a binding
    // loop on Qt 6.7. So the title counts at its width on one line, as before
    // it wrapped. A header a dialog puts in its place counts as it is.
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            contentWidth + leftPadding + rightPadding,
                            header === titleLabel
                                ? Math.ceil(titleMetrics.advanceWidth) + titleLabel.leftPadding + titleLabel.rightPadding
                                : implicitHeaderWidth,
                            implicitFooterWidth)
    TextMetrics { id: titleMetrics; font: titleLabel.font; text: root.title }

    // Centred, or on a phone where the sheet or the page goes. Not Bindings:
    // Qt keeps a dialog inside its window and reads back where it put it, and
    // a Binding whose value didn't stick restores nothing when it ends.
    x: d.phone ? d.origin.x : !parent ? 0 : (parent.width - width) / 2
    y: d.phone ? d.origin.y + (d.page ? d.offset : d.hostHeight - d.keyboard - height + d.offset)
               : !parent ? 0 : (parent.height - height) / 2
    width: !parent ? preferredWidth : Math.min(preferredWidth, parent.width - 2 * d.margin)
    height: !parent || anchors.centerIn ? implicitHeight
          : Math.min(implicitHeight, parent.height - 2 * d.margin)

    // On a phone the sheet or the page sizes it, over the app's own size;
    // that comes back when it closes or the host widens.
    Binding { target: root; property: "width"; value: d.host ? d.host.width : 0; when: d.phone }
    Binding {
        target: root; property: "height"; when: d.phone
        value: d.page ? d.hostHeight - d.keyboard
                      : Math.min(root.implicitHeight, d.hostHeight - d.keyboard - Theme.controls.dialog.sheetTopGap)
    }
    Connections {
        target: d.phone && d.host ? d.host.Window.window : null
        function onActiveFocusItemChanged() { d.reveal() }
    }
    onAboutToShow: {
        d.centredOn = !anchors.centerIn ? "" : anchors.centerIn === parent ? "parent" : "overlay"
        d.showing = true
    }

    // Not a disabled Transition: a popup runs it anyway, and opened and
    // closed would come 200 ms late.
    enter: d.phone ? d.slideIn : null
    exit: d.phone ? d.slideOut : null

    onClosed: {
        d.showing = false
        d.offset = 0
    }
    // A body it no longer shows is taken out.
    onBodyChanged: {
        if (d.shownBody && d.shownBody !== body)
            d.shownBody.parent = null
        d.shownBody = body
        if (!body)
            return
        body.parent = bodyColumn
        body.Layout.fillWidth = true
    }

    Overlay.modal: Rectangle {
        objectName: "modalScrim"
        color: Theme.controls.dialog.scrim

        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    background: Rectangle {
        id: bg
        color: root.backgroundColor
        border.color: root.borderColor
        border.width: d.page ? 0 : Theme.controls.dialog.borderWidth
        radius: root.sheet ? Theme.controls.dialog.sheetRadius : d.page ? 0 : Theme.controls.dialog.radius
        // Only for a sheet: setting any corner's radius redraws the whole border.
        Binding on bottomLeftRadius { when: root.sheet; value: 0 }
        Binding on bottomRightRadius { when: root.sheet; value: 0 }

        Rectangle {
            id: handle
            visible: root.dragToClose
            anchors.horizontalCenter: parent.horizontalCenter
            y: Theme.spacing.small
            width: Theme.controls.dialog.handleWidth
            height: Theme.controls.dialog.handleHeight
            radius: height / 2
            color: Theme.controls.dialog.handle
        }

        // The handle and the title drag it, not the body: a swipe there scrolls.
        Item {
            id: dragArea
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.max(Theme.size.touchTarget, root.header ? root.header.height : 0)

            // Scene positions, so moving the sheet doesn't move the measure.
            DragHandler {
                enabled: root.dragToClose
                target: null
                xAxis.enabled: false
                onCentroidChanged: if (active)
                    d.offset = Math.max(0, centroid.scenePosition.y - centroid.scenePressPosition.y)
                onActiveChanged: {
                    if (active || !root.sheet)
                        return
                    if (d.offset > root.height / 4)
                        root.reject()
                    else
                        snapBack.start()
                }
            }
        }

        NumberAnimation { id: snapBack; target: d; property: "offset"; to: 0; duration: 150; easing.type: Easing.OutCubic }

        Rectangle {
            visible: d.page
            y: root.header ? root.header.height : 0
            width: parent.width
            height: Theme.size.borderWidth
            color: Theme.controls.dialog.separator
        }

        LogosIconButton {
            id: closeButton
            visible: d.page && (root.closePolicy & Popup.CloseOnEscape) !== 0
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacing.tiny
            y: d.notch + (root.header ? Math.max(0, (root.header.height - d.notch - height) / 2) : 0)
            size: Theme.size.touchTarget
            flat: true
            iconSource: LogosIcons.close
            Accessible.name: qsTr("Close")
            onClicked: root.reject()
        }
    }

    header: LogosText {
        id: titleLabel
        text: root.title
        wrapMode: Text.Wrap
        color: Theme.controls.dialog.text
        font.pixelSize: Theme.typography.primaryText
        font.weight: Theme.typography.weightBold
        leftPadding: Theme.spacing.large
        topPadding: d.notch + (root.dragToClose ? Theme.spacing.large + Theme.spacing.small : Theme.spacing.large)
        rightPadding: closeButton.visible ? closeButton.width + Theme.spacing.tiny : Theme.spacing.large
        bottomPadding: Theme.spacing.small
        visible: root.title.length > 0
    }

    contentItem: LogosScrollView {
        id: scroller
        implicitWidth: bodyColumn.implicitWidth
        implicitHeight: bodyColumn.implicitHeight + bottomPadding
        // Clear of the safe area; with buttons, the footer is.
        bottomPadding: d.hasActions ? 0 : d.safeArea

        ColumnLayout {
            id: bodyColumn
            width: scroller.availableWidth
            spacing: Theme.spacing.medium

            LogosText {
                id: messageText
                Layout.fillWidth: true
                visible: root.message.length > 0
                text: root.message
                color: Theme.controls.dialog.textSecondary
                font.pixelSize: Theme.typography.secondaryText
                wrapMode: Text.WordWrap
            }
        }
    }

    footer: Rectangle {
        id: footerWrap
        color: "transparent"
        visible: d.hasActions
        implicitHeight: visible ? actions.implicitHeight + Theme.spacing.medium + Theme.spacing.large + d.safeArea : 0

        GridLayout {
            id: actions
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Theme.spacing.large
            anchors.rightMargin: Theme.spacing.large
            anchors.topMargin: Theme.spacing.medium
            flow: d.phone ? GridLayout.TopToBottom : GridLayout.LeftToRight
            rowSpacing: Theme.spacing.small
            columnSpacing: Theme.spacing.small
            children: d.footerItems
        }
    }
}
