import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

// LogosAccountItem — what names an account, a key or a peer: a title over
// its key, cut to its two ends, and a value on the right, such as a balance:
//     Savings                        1,250.00 TT
//     8552fc20…87c02a  ⧉
// With no title the key is the headline. Content only, with no background
// and no tap of its own: a LogosItemDelegate's contentItem (a list's row, a
// combo box's entry), the closed combo box's contentItem (give it the box's
// paddings, clear of the chevron), or a card's line.
//
// When the value doesn't fit beside the key it goes under it, by what fits
// rather than the width class. The title elides; the key keeps both ends.
//
// Public API:
//     title             a name or a role ("" for none)
//     key               the full key or address; shown shortened
//     keyHead, keyTail  the characters kept at each end (default 8 and 6); a
//                       key no longer than both and the ellipsis shows whole
//     shortKey          the key as shown (read-only)
//     value             trailing text, e.g. a formatted balance ("" for none)
//     valueColor        (default Theme.palette.primary, the accent)
//     copyable          a LogosCopyButton beside the key that copies the
//                       full key (default false), named for the account it
//                       copies ("Copy key: Savings"), so the rows of a list differ
//     stacked           the value is under the key (read-only)
//     copied(value)     forwarded from the copy button
//
// Its accessible name is the title, the shortened key and the value.
//
// Read-only inspection aliases:
//     titleItem, keyItem, valueItem, copyButtonItem
//
// Example:
//     LogosComboBox {
//         id: from
//         model: accounts   // [{ name, address, balance }]
//         textRole: "name"  // what the closed box shows
//         delegate: LogosItemDelegate {
//             required property var modelData
//             required property int index
//             width: from.width
//             highlighted: from.highlightedIndex === index
//             // Two lines: taller than a one-line row.
//             implicitHeight: Math.max(Theme.controls.listItem.height,
//                                      implicitContentHeight + topPadding + bottomPadding)
//             contentItem: LogosAccountItem {
//                 title: modelData.name
//                 key: modelData.address
//                 value: modelData.balance
//             }
//         }
//     }
Control {
    id: root

    property string title: ""
    property string key: ""
    property int keyHead: 8
    property int keyTail: 6
    property string value: ""
    property color valueColor: Theme.palette.primary
    property bool copyable: false

    readonly property string shortKey: {
        const head = Math.max(0, root.keyHead)
        const tail = Math.max(0, root.keyTail)
        if (root.key.length <= head + tail + 1)
            return root.key
        return root.key.slice(0, head) + "…" + (tail > 0 ? root.key.slice(-tail) : "")
    }
    readonly property bool stacked: d.stacked

    signal copied(string value)

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias titleItem: titleText
    readonly property alias keyItem: keyText
    readonly property alias valueItem: valueText
    readonly property alias copyButtonItem: copyButton

    QtObject {
        id: d
        readonly property bool titled: root.title.length > 0
        readonly property bool hasValue: root.value.length > 0
        readonly property bool hasCopy: root.copyable && root.key.length > 0
        // Beside the key while the key and the value fit in a line.
        readonly property bool stacked: hasValue && root.availableWidth > 0
            && root.availableWidth < keyRow.implicitWidth + grid.columnSpacing + valueText.implicitWidth
    }

    hoverEnabled: false
    focusPolicy: Qt.NoFocus
    activeFocusOnTab: false

    implicitWidth: contentItem.implicitWidth + leftPadding + rightPadding
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding

    Accessible.role: Accessible.StaticText
    Accessible.name: [root.title, root.shortKey, root.value].filter(part => part !== "").join(", ")

    contentItem: GridLayout {
        id: grid
        columns: d.stacked ? 1 : 2
        columnSpacing: Theme.spacing.large
        rowSpacing: Theme.spacing.tiny / 2

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter
            spacing: Theme.spacing.tiny / 2

            LogosText {
                id: titleText
                Layout.fillWidth: true
                visible: d.titled
                text: root.title
                elide: Text.ElideRight
                font.pixelSize: Theme.typography.primaryText
                font.weight: Theme.typography.weightMedium
                color: root.enabled ? Theme.palette.text : Theme.palette.textMuted
            }

            RowLayout {
                id: keyRow
                Layout.fillWidth: true
                spacing: Theme.spacing.tiny
                visible: root.key.length > 0

                LogosText {
                    id: keyText
                    // Its own width, so the copy button sits right after it;
                    // narrower than that only when the item is.
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.maximumWidth: Math.ceil(implicitWidth)
                    text: root.shortKey
                    elide: Text.ElideMiddle
                    font.family: Theme.typography.publicSans
                    font.pixelSize: d.titled ? Theme.typography.secondaryText : Theme.typography.primaryText
                    font.weight: d.titled ? Theme.typography.weightRegular : Theme.typography.weightMedium
                    color: !root.enabled ? Theme.palette.textMuted
                         : d.titled ? Theme.palette.textSecondary : Theme.palette.text
                }

                LogosCopyButton {
                    id: copyButton
                    Layout.alignment: Qt.AlignVCenter
                    visible: d.hasCopy
                    value: root.key
                    enabled: root.enabled
                    Accessible.name: qsTr("Copy key: %1").arg(d.titled ? root.title : root.shortKey)
                    onCopied: function(v) { root.copied(v) }
                }

                Item {
                    Layout.fillWidth: true
                }
            }
        }

        LogosText {
            id: valueText
            visible: d.hasValue
            Layout.alignment: (d.stacked ? Qt.AlignLeft : Qt.AlignRight) | Qt.AlignVCenter
            Layout.maximumWidth: root.availableWidth
            text: root.value
            elide: Text.ElideRight
            font.pixelSize: Theme.typography.primaryText
            color: root.enabled ? root.valueColor : Theme.palette.textMuted
        }
    }
}
