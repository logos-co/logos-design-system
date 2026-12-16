import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Logos.Theme
import Logos.Icons


// Public API summary:
//     model, columns, loading, empty, emptyText
//     selectionMode, selectedIndices, allSelected
//     sortRole, sortOrder
//     rowHeight, headerHeight
//     rowDelegate, headerDelegate, emptyDelegate, loadingDelegate
//     phoneCards, cardDelegate, showingCards
//     rowMenu, menuRow, menuRowIndex, rowsOpen
//     view (read-only alias to inner ListView), cardsView (the cards' ListView)
//
// Signals: rowClicked, rowDoubleClicked, selectionChanged, headerClicked,
//          sortRequested
//
// Sizing: each LogosTableColumn declares minWidth and (optional) preferredWidth /
// maxWidth / fillWidth. Wider than total preferred -> columns at preferredWidth,
// fillWidth columns absorb leftover. Between min and preferred -> columns shrink
// proportionally. Narrower than total min -> columns pinned to minWidth and a
// horizontal scrollbar appears; the header scrolls with the body. Before that,
// columns with a priority drop out, the highest number first.
//
// On a phone: with phoneCards, a phone-wide table shows each row as a card, a
// LogosListRow titled with the first column and the others below it, or your
// own cardDelegate (rowItem and rowIndex are in its context). A column's
// `card` puts it in the title, the line under it, a badge, or nowhere. A tap
// emits rowClicked; in a table with selection, a tap selects instead. With
// rowsOpen, a card shows › for the row it opens. There is no header, so no
// sorting.
//
// Row actions: give rowMenu a LogosMenu and each row, and each card, shows a
// ⋯ that opens it, at the end where a column can't push it out. menuRow and
// menuRowIndex say which row it was opened for. Nothing needs hover or a
// double-click: open a row on rowClicked.
//
// Sorting is consumer-driven. Clicking a sortable header cycles sortOrder and
// emits sortRequested(role, order). A titled or sortable header cell is
// tappable across its whole width; an untitled, non-sortable one is not.
//
// Selection (when selectionMode !== None): a checkbox column is auto-prepended
// at index 0. In Multi mode the header gets a select-all checkbox. At touch
// density a tap anywhere in a checkbox cell toggles it, and a row shows when
// it is pressed or selected.
//
// Example:
//     LogosTable {
//         model: packages
//         selectionMode: LogosTable.Multi
//         onSortRequested: (role, order) => backend.applySort(role, order)
//         columns: [
//             LogosTableColumn { title: qsTr("Name");   role: "name";   minWidth: 150; preferredWidth: 220; sortable: true },
//             LogosTableColumn { title: qsTr("Status"); role: "status"; minWidth: 120; cellDelegate: badgeComponent }
//         ]
//     }
Rectangle {
    id: root

    enum SelectionMode { None, Single, Multi }

    // ─── Properties: model + columns ───
    property var model: null
    property list<QtObject> columns: []

    // ─── Properties: state ───
    property bool loading: false
    property bool empty: d._isModelEmpty()
    property string emptyText: qsTr("No items")

    // ─── Properties: selection ───
    property int selectionMode: LogosTable.None
    property var selectedIndices: []
    readonly property bool allSelected: selectedIndices.length > 0
                                        && d._modelCount > 0
                                        && selectedIndices.length === d._modelCount

    // ─── Properties: sort state (consumer-driven) ───
    property string sortRole: ""
    property int sortOrder: Qt.AscendingOrder

    // ─── Properties: dimensions ───
    property int rowHeight: Theme.controls.table.rowHeight
    property int headerHeight: Theme.controls.table.headerHeight

    // Default horizontal inset applied to every body cell + header cell
    property int defaultCellPadding: Theme.spacing.medium

    // ─── Properties: overrides ───
    property Component rowDelegate: null
    property Component headerDelegate: null
    property Component emptyDelegate: null
    property Component loadingDelegate: null

    // ─── Properties: phones ───
    property bool phoneCards: false
    property Component cardDelegate: null
    readonly property bool showingCards: phoneCards && Theme.windowClass(width) === "phone"
    property bool rowsOpen: false

    // ─── Properties: row actions ───
    property LogosMenu rowMenu: null
    readonly property var menuRow: d.menuRow
    readonly property int menuRowIndex: d.menuRowIndex

    // ─── Read-only inspection aliases ───
    readonly property alias view: list
    readonly property alias headerItem: header
    readonly property alias cardsView: cards

    // ─── Signals ───
    signal rowClicked(int index, var row)
    signal rowDoubleClicked(int index, var row)
    signal selectionChanged()
    signal headerClicked(string role)
    signal sortRequested(string role, int order)

    property QtObject d: QtObject {
        id: d

        readonly property var effectiveColumns: {
            let all = root.columns
            if (root.selectionMode !== LogosTable.None)
                all = [_selectionColumn].concat(all)
            if (root.rowMenu)
                all = all.concat([_menuColumn])
            return all
        }

        property var menuRow: null
        property int menuRowIndex: -1

        function openMenu(index, row, anchor) {
            menuRowIndex = index
            menuRow = row
            root.rowMenu.popupUnder(anchor)
        }

        // Indices of the columns dropped for want of width. A string, so the
        // columns below change only when the set does, not on every resize.
        readonly property string dropped: {
            const kept = []
            for (let i = 0; i < effectiveColumns.length; ++i)
                kept.push(i)
            const minOf = () => kept.reduce((sum, i) => sum + effectiveColumns[i].minWidth, 0)
            while (root.width > 0 && minOf() > root.width) {
                let worst = -1
                for (let k = 0; k < kept.length; ++k) {
                    const p = effectiveColumns[kept[k]].priority || 0
                    if (p > 0 && (worst < 0 || p > (effectiveColumns[kept[worst]].priority || 0)))
                        worst = k
                }
                if (worst < 0)
                    break
                kept.splice(worst, 1)
            }
            const gone = []
            for (let i = 0; i < effectiveColumns.length; ++i)
                if (kept.indexOf(i) < 0)
                    gone.push(i)
            return gone.join(",")
        }

        readonly property var shownColumns: {
            if (dropped === "")
                return effectiveColumns
            const gone = dropped.split(",").map(Number)
            return effectiveColumns.filter((column, i) => gone.indexOf(i) < 0)
        }

        readonly property int totalMinWidth: {
            var s = 0
            for (var i = 0; i < shownColumns.length; i++) s += shownColumns[i].minWidth
            return s
        }

        // The column that took the leftover width has dropped out: the rest share it.
        readonly property bool shareLeftover: dropped !== "" && !shownColumns.some(column => column.fillWidth)

        function cellText(row, column) {
            return row && column && column.role !== "" ? String(row[column.role] ?? "") : ""
        }

        // The card's title is the first column left to it; the line, the rest.
        readonly property var cardText: Array.prototype.filter.call(root.columns, column => column.card === "")
        readonly property var cardBadges: Array.prototype.filter.call(root.columns, column => column.card === "badge")

        function cardSubtitle(row) {
            const parts = []
            for (let i = 1; i < cardText.length; ++i) {
                const text = cellText(row, cardText[i])
                if (text !== "")
                    parts.push(text)
            }
            return parts.join(" · ")
        }

        readonly property int _modelCount: {
            if (!root.model) return 0
            if (root.model.count !== undefined) return root.model.count
            if (root.model.length !== undefined) return root.model.length
            return list.count
        }

        property LogosTableColumn _menuColumn: LogosTableColumn {
            minWidth: Theme.size.touchTarget
            maxWidth: Theme.size.touchTarget
            cellPadding: 0
            cellDelegate: _menuCell
        }

        property LogosTableColumn _selectionColumn: LogosTableColumn {
            minWidth: Theme.controls.table.selectionColumnWidth
            preferredWidth: Theme.controls.table.selectionColumnWidth
            maxWidth: Theme.controls.table.selectionColumnWidth
            cellPadding: 0
            cellDelegate: _selectionCell
            headerCellDelegate: _selectionHeader
        }

        function _isModelEmpty() {
            return _modelCount === 0
        }

        function _toggleRow(idx) {
            var copy = selectedIndices.slice()
            var pos = copy.indexOf(idx)
            if (root.selectionMode === LogosTable.Single) {
                copy = pos >= 0 ? [] : [idx]
            } else {
                if (pos >= 0) copy.splice(pos, 1)
                else copy.push(idx)
            }
            root.selectedIndices = copy
            root.selectionChanged()
        }

        function _toggleAll() {
            if (root.allSelected) {
                root.selectedIndices = []
            } else {
                var all = []
                for (var i = 0; i < d._modelCount; i++) all.push(i)
                root.selectedIndices = all
            }
            root.selectionChanged()
        }

        function _onHeaderClick(col) {
            root.headerClicked(col.role)
            if (col.sortable && col.role !== "") {
                var nextOrder = (root.sortRole === col.role
                                 && root.sortOrder === Qt.AscendingOrder)
                                ? Qt.DescendingOrder : Qt.AscendingOrder
                root.sortRequested(col.role, nextOrder)
            }
        }

        function _isSelected(idx) {
            return selectedIndices.indexOf(idx) >= 0
        }

        function _maxWidthOrInf(col) {
            return col.maxWidth >= 0 ? col.maxWidth : Number.POSITIVE_INFINITY
        }

        function _cellPadFor(col) {
            return col.cellPadding >= 0 ? col.cellPadding : root.defaultCellPadding
        }
    }

    color: "transparent"
    clip: true

    Flickable {
        id: hScroll
        anchors.fill: parent
        visible: !root.showingCards
        contentWidth: Math.max(width, d.totalMinWidth)
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
            width: hScroll.contentWidth

            Rectangle {
                id: header
                width: parent.width
                height: root.headerHeight
                visible: root.headerDelegate === null
                color: Theme.palette.backgroundButton
                radius: Theme.spacing.radiusLarge
                clip: true

                RowLayout {
                    anchors.fill: parent
                    spacing: 0

                    Repeater {
                        model: d.shownColumns

                        Item {
                            Layout.minimumWidth: modelData.minWidth
                            Layout.preferredWidth: modelData.preferredWidth
                            Layout.maximumWidth: d._maxWidthOrInf(modelData)
                            Layout.fillWidth: modelData.fillWidth || d.shareLeftover
                            Layout.fillHeight: true

                            Rectangle {
                                anchors.fill: parent
                                color: Theme.controls.table.headerBackground
                            }

                            Loader {
                                anchors.fill: parent
                                anchors.leftMargin: d._cellPadFor(modelData)
                                anchors.rightMargin: d._cellPadFor(modelData)

                                property var columnDef: modelData
                                property int columnIndex: index

                                sourceComponent: columnDef.headerCellDelegate || _defaultHeaderCell
                            }
                        }
                    }
                }
            }

            Loader {
                width: parent.width
                visible: root.headerDelegate !== null
                sourceComponent: root.headerDelegate
            }

            ListView {
                id: list
                width: parent.width
                height: hScroll.height - (header.visible ? header.height : 0)
                model: root.model
                clip: true
                interactive: !root.loading
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Loader {
                    width: ListView.view.width
                    height: root.rowHeight

                    property var rowItem: model
                    property int rowIndex: index

                    sourceComponent: root.rowDelegate || _defaultRowDelegate
                }
            }
        }
    }

    // ─── Phones: a card per row ───
    LogosListView {
        id: cards
        anchors.fill: parent
        visible: root.showingCards
        spacing: 0
        interactive: !root.loading
        model: root.showingCards ? root.model : null

        delegate: Loader {
            width: ListView.view.width

            property var rowItem: model
            property int rowIndex: index

            sourceComponent: root.cardDelegate || _defaultCard
        }
    }

    // ─── Empty state overlay ───
    Loader {
        anchors.centerIn: parent
        active: root.empty && !root.loading
        sourceComponent: root.emptyDelegate || _defaultEmptyDelegate
    }

    // ─── Loading state overlay ───
    Loader {
        anchors.centerIn: parent
        active: root.loading
        sourceComponent: root.loadingDelegate || _defaultLoadingDelegate
    }

    // ─── Default sub-components ───
    Component {
        id: _defaultHeaderCell

        Item {
            readonly property bool _isSorted: columnDef.role !== ""
                                              && columnDef.role === root.sortRole
            readonly property bool _isAscending: _isSorted
                                                 && root.sortOrder === Qt.AscendingOrder

            // The whole cell, padding included, is the tap target; an untitled,
            // non-sortable cell (an actions column) is none.
            MouseArea {
                objectName: "headerTapArea"
                anchors.fill: parent
                anchors.leftMargin: -d._cellPadFor(columnDef)
                anchors.rightMargin: -d._cellPadFor(columnDef)
                enabled: columnDef.sortable || columnDef.title !== ""
                cursorShape: columnDef.sortable ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: d._onHeaderClick(columnDef)
                z: -1
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                Item {
                    Layout.fillWidth: (columnDef.alignment & Qt.AlignRight)
                                      || (columnDef.alignment & Qt.AlignHCenter)
                }

                LogosText {
                    text: columnDef.title
                    color: Theme.controls.table.headerText
                    font.pixelSize: Theme.typography.secondaryText
                    font.weight: Theme.typography.weightMedium
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }

                // Stacked triangles. Each is independently dimmed unless
                // the column is the active sort AND its direction matches —
                // gives a clear "this column is sorted ↑" / "↓" affordance
                // instead of relying on rotating a single symmetric icon.
                ColumnLayout {
                    Layout.leftMargin: columnDef.sortable ? Theme.spacing.tiny : 0
                    Layout.preferredWidth: Theme.controls.table.sortIconWidth
                    Layout.preferredHeight: Theme.controls.table.sortIconHeight * 2
                    Layout.alignment: Qt.AlignVCenter
                    visible: columnDef.sortable
                    spacing: 0

                    Image {
                        Layout.preferredWidth: Theme.controls.table.sortIconWidth
                        Layout.preferredHeight: Theme.controls.table.sortIconHeight
                        source: LogosIcons.triangleUp
                        sourceSize.width: 24
                        sourceSize.height: 12
                        fillMode: Image.PreserveAspectFit
                        opacity: (parent.parent.parent._isSorted
                                  && parent.parent.parent._isAscending) ? 1.0 : 0.35
                    }
                    Image {
                        Layout.preferredWidth: Theme.controls.table.sortIconWidth
                        Layout.preferredHeight: Theme.controls.table.sortIconHeight
                        source: LogosIcons.triangleDown
                        sourceSize.width: 24
                        sourceSize.height: 12
                        fillMode: Image.PreserveAspectFit
                        opacity: (parent.parent.parent._isSorted
                                  && !parent.parent.parent._isAscending) ? 1.0 : 0.35
                    }
                }

                Item {
                    Layout.fillWidth: !(columnDef.alignment & Qt.AlignRight)
                }
            }
        }
    }

    Component {
        id: _defaultRowDelegate

        Item {
            id: _rowRoot
            readonly property var capturedRowItem: rowItem
            readonly property int capturedRowIndex: rowIndex

            Rectangle {
                anchors.fill: parent
                visible: Theme.touch && color.a > 0
                color: rowMouse.pressed ? Theme.controls.table.backgroundPressed
                     : d._isSelected(_rowRoot.capturedRowIndex)
                       ? Theme.controls.table.backgroundSelected : "transparent"
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                Repeater {
                    model: d.shownColumns

                    Item {
                        Layout.minimumWidth: modelData.minWidth
                        Layout.preferredWidth: modelData.preferredWidth
                        Layout.maximumWidth: d._maxWidthOrInf(modelData)
                        Layout.fillWidth: modelData.fillWidth || d.shareLeftover
                        Layout.fillHeight: true

                        Loader {
                            anchors.fill: parent
                            anchors.leftMargin: d._cellPadFor(modelData)
                            anchors.rightMargin: d._cellPadFor(modelData)

                            property var columnDef: modelData
                            property int columnIndex: index
                            property var rowItem: _rowRoot.capturedRowItem
                            property int rowIndex: _rowRoot.capturedRowIndex

                            sourceComponent: columnDef.cellDelegate || _defaultBodyCell
                        }
                    }
                }
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.rowClicked(_rowRoot.capturedRowIndex, _rowRoot.capturedRowItem)
                onDoubleClicked: root.rowDoubleClicked(_rowRoot.capturedRowIndex, _rowRoot.capturedRowItem)
                z: -1
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Theme.size.borderWidth
                color: Theme.controls.table.grid
            }
        }
    }

    Component {
        id: _defaultBodyCell

        Item {
            LogosText {
                anchors.fill: parent
                text: rowItem && columnDef.role !== "" ? (rowItem[columnDef.role] || "") : ""
                color: Theme.controls.table.text
                font.pixelSize: Theme.typography.primaryText
                horizontalAlignment: (columnDef.alignment & Qt.AlignHCenter) ? Text.AlignHCenter
                                   : (columnDef.alignment & Qt.AlignRight)   ? Text.AlignRight
                                   : Text.AlignLeft
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
        }
    }

    Component {
        id: _selectionCell

        MouseArea {
            enabled: Theme.touch
            onClicked: d._toggleRow(rowIndex)

            LogosCheckbox {
                anchors.centerIn: parent
                checked: d._isSelected(rowIndex)
                onClicked: d._toggleRow(rowIndex)
            }
        }
    }

    Component {
        id: _menuCell

        Item {
            LogosIconButton {
                id: rowMenuButton
                objectName: "rowMenuButton"
                anchors.centerIn: parent
                size: Theme.size.touchTarget
                flat: true
                iconSource: LogosIcons.more
                Accessible.name: qsTr("More")
                onClicked: d.openMenu(rowIndex, rowItem, rowMenuButton)
            }
        }
    }

    Component {
        id: _selectionHeader

        MouseArea {
            enabled: Theme.touch && root.selectionMode === LogosTable.Multi
            onClicked: d._toggleAll()

            LogosCheckbox {
                anchors.centerIn: parent
                visible: root.selectionMode === LogosTable.Multi
                checked: root.allSelected
                onClicked: d._toggleAll()
            }
        }
    }

    Component {
        id: _defaultCard

        LogosListRow {
            id: card
            readonly property var capturedRowItem: rowItem
            readonly property int capturedRowIndex: rowIndex
            readonly property bool selectable: root.selectionMode !== LogosTable.None

            title: d.cellText(capturedRowItem, d.cardText[0])
            subtitle: d.cardSubtitle(capturedRowItem)
            selected: selectable && d._isSelected(capturedRowIndex)
            showChevron: root.rowsOpen && !selectable
            accessory: selectable || root.rowMenu || d.cardBadges.length > 0 ? trailing : null
            onClicked: selectable ? d._toggleRow(capturedRowIndex)
                                  : root.rowClicked(capturedRowIndex, capturedRowItem)

            // Badges, the checkbox and ⋯; unparented until the card shows them.
            property RowLayout trailing: RowLayout {
                spacing: Theme.spacing.small

                Repeater {
                    model: d.cardBadges
                    Loader {
                        objectName: "cardBadge"
                        property var columnDef: modelData
                        property var rowItem: card.capturedRowItem
                        property int rowIndex: card.capturedRowIndex
                        sourceComponent: columnDef.cellDelegate || _defaultCardBadge
                    }
                }

                LogosCheckbox {
                    visible: card.selectable
                    checked: d._isSelected(card.capturedRowIndex)
                    onToggled: {
                        d._toggleRow(card.capturedRowIndex)
                        checked = Qt.binding(() => d._isSelected(card.capturedRowIndex))
                    }
                }

                LogosIconButton {
                    id: cardMenuButton
                    objectName: "cardMenuButton"
                    visible: root.rowMenu !== null
                    size: Theme.size.touchTarget
                    flat: true
                    iconSource: LogosIcons.more
                    Accessible.name: qsTr("More")
                    onClicked: d.openMenu(card.capturedRowIndex, card.capturedRowItem, cardMenuButton)
                }
            }
        }
    }

    Component {
        id: _defaultCardBadge

        LogosBadge {
            text: d.cellText(rowItem, columnDef)
            visible: text !== ""
        }
    }

    Component {
        id: _defaultEmptyDelegate

        // Wraps inside a narrow table rather than run past its sides.
        LogosText {
            width: Math.min(implicitWidth, root.width - 2 * Theme.pageMargin(root.width))
            text: root.emptyText
            color: Theme.palette.textSecondary
            font.pixelSize: Theme.typography.primaryText
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }
    }

    Component {
        id: _defaultLoadingDelegate

        LogosSpinner {
            running: root.loading
        }
    }
}
