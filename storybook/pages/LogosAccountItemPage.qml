import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

// Catalog page for LogosAccountItem: title · key · value.
Rectangle {
    property string figmaUrl: ""
    property bool designed: false

    color: Theme.palette.background
    implicitHeight: content.implicitHeight + 2 * Theme.spacing.xxlarge

    component Section: ColumnLayout {
        property alias title: heading.text
        Layout.fillWidth: true
        spacing: Theme.spacing.medium

        LogosText {
            id: heading
            font.pixelSize: Theme.typography.primaryText
            font.weight: Theme.typography.weightBold
            color: Theme.palette.text
        }
        Rectangle {
            Layout.fillWidth: true; height: Theme.size.borderWidth
            color: Theme.palette.borderHairline
        }
    }

    component Caption: LogosText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        font.pixelSize: Theme.typography.secondaryText
        color: Theme.palette.textTertiary
    }

    readonly property var accounts: [
        { name: "Savings", address: "8552fc20a1b2c3d4e5f60718293a4b5c6d7e8f9087c02a", balance: "1,250.00 TestToken" },
        { name: "Validator rewards", address: "3fa9e01b77c4d2a58e6b90f1c3d7a2e4b5c6d7e8f90a1b2c", balance: "48.5 TestToken" },
        { name: "", address: "b0e4c1f2a3d5e6f708192a3b4c5d6e7f8091a2b3c4d5e6f7", balance: "0 TestToken" }
    ]

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: Theme.spacing.xxlarge
        spacing: Theme.spacing.xxlarge

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.spacing.tiny

            LogosText {
                text: "LogosAccountItem"
                font.pixelSize: Theme.typography.titleText
                font.weight: Theme.typography.weightBold
                color: Theme.palette.text
            }
            LogosText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "Public API: title, key, keyHead, keyTail, shortKey, monoKey, value, valueColor, copyable, stacked, copied(value)"
                font.pixelSize: Theme.typography.secondaryText
                color: Theme.palette.textSecondary
            }
            Caption {
                text: "A title over its key, cut to its two ends, and a value on the right in the accent colour. "
                      + "Content only: a delegate's contentItem, a combo box's, or a card's line. "
                      + "When the value doesn't fit beside the key it goes under it."
            }
        }

        Section {
            title: "On its own"

            LogosAccountItem {
                Layout.fillWidth: true
                Layout.maximumWidth: 480
                title: "Savings"
                key: accounts[0].address
                value: accounts[0].balance
            }
            LogosAccountItem {
                Layout.fillWidth: true
                Layout.maximumWidth: 480
                key: accounts[2].address
                value: accounts[2].balance
                copyable: true
            }
            Caption { text: "Untitled, the key is the headline. copyable adds a button that copies the full key." }
            LogosAccountItem {
                Layout.fillWidth: true
                Layout.maximumWidth: 480
                title: "Wired to the sequencer"
                key: accounts[1].address
                keyHead: 6
                keyTail: 4
                monoKey: true
            }
            Caption { text: "keyHead 6, keyTail 4, monoKey, no value." }
        }

        Section {
            title: "Too narrow for the value beside the key"

            LogosAccountItem {
                Layout.fillWidth: true
                Layout.maximumWidth: 260
                title: "Savings"
                key: accounts[0].address
                value: "1,250.000000 TestToken"
            }
        }

        Section {
            title: "In a combo box"

            LogosComboBox {
                id: from
                Layout.fillWidth: true
                Layout.maximumWidth: 480
                implicitHeight: Math.max(Theme.controls.combo.height,
                                         implicitContentHeight + topPadding + bottomPadding)
                model: accounts
                textRole: "name"
                currentIndex: 0

                contentItem: LogosAccountItem {
                    title: from.currentIndex >= 0 ? accounts[from.currentIndex].name : ""
                    key: from.currentIndex >= 0 ? accounts[from.currentIndex].address : ""
                    value: from.currentIndex >= 0 ? accounts[from.currentIndex].balance : ""
                    // As the box's own text: clear of its edge and its chevron.
                    leftPadding: Theme.controls.combo.paddingX
                    rightPadding: (from.indicator ? from.indicator.width : Theme.controls.combo.indicatorSize)
                                  + Theme.controls.combo.paddingX
                    topPadding: Theme.spacing.small
                    bottomPadding: Theme.spacing.small
                }

                delegate: LogosItemDelegate {
                    id: entry
                    required property var modelData
                    required property int index
                    width: from.popupListView ? from.popupListView.width : from.width
                    highlighted: from.highlightedIndex === index
                    implicitHeight: Math.max(Theme.controls.listItem.height,
                                             implicitContentHeight + topPadding + bottomPadding)
                    topPadding: Theme.spacing.small
                    bottomPadding: Theme.spacing.small
                    contentItem: LogosAccountItem {
                        title: entry.modelData.name
                        key: entry.modelData.address
                        value: entry.modelData.balance
                    }
                }
            }
            Caption { text: "The delegate is a LogosItemDelegate with a LogosAccountItem as its contentItem, and so is the closed box." }
        }

        Section {
            title: "As list rows"

            Repeater {
                model: accounts
                LogosItemDelegate {
                    id: row
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.maximumWidth: 480
                    implicitHeight: Math.max(Theme.controls.listItem.height,
                                             implicitContentHeight + topPadding + bottomPadding)
                    topPadding: Theme.spacing.small
                    bottomPadding: Theme.spacing.small
                    contentItem: LogosAccountItem {
                        title: row.modelData.name
                        key: row.modelData.address
                        value: row.modelData.balance
                        copyable: true
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
