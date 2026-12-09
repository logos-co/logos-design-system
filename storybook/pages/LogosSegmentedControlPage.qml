import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

// Catalog page for LogosSegmentedControl: one choice out of two to four.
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

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: Theme.spacing.xxlarge
        spacing: Theme.spacing.xxlarge

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.spacing.tiny

            LogosText {
                text: "LogosSegmentedControl"
                font.pixelSize: Theme.typography.titleText
                font.weight: Theme.typography.weightBold
                color: Theme.palette.text
            }
            LogosText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "Public API: model, currentIndex, activated(index), count, currentText, textAt(index), "
                      + "pillColor, containerColor, borderColor, animationDuration"
                font.pixelSize: Theme.typography.secondaryText
                color: Theme.palette.textSecondary
            }
            Caption {
                text: "One choice out of two to four, for a mode inside a form or a panel. Equal segments fill "
                      + "the width; Tab or a click focuses it, the arrow keys, Home and End choose. The app owns "
                      + "currentIndex: the control only emits activated(index). To switch pages, use LogosTabBar."
            }
        }

        Section {
            title: "Two options"

            // The app's state, which the control's currentIndex is bound to.
            QtObject {
                id: bridge
                property bool toL1: true
            }

            LogosSegmentedControl {
                id: direction
                Layout.fillWidth: true
                Layout.maximumWidth: 420
                model: ["LEZ → L1", "L1 → LEZ"]
                currentIndex: bridge.toL1 ? 0 : 1
                onActivated: index => bridge.toL1 = index === 0
                Accessible.name: "Bridge direction"
            }
            RowLayout {
                spacing: Theme.spacing.medium
                Caption {
                    Layout.fillWidth: false
                    text: "Chosen: " + direction.currentText
                }
                LogosButton {
                    text: "Reset"
                    onClicked: bridge.toL1 = true
                }
            }
            Caption { text: "currentIndex is bound to the app's state, and a reset from the app moves the control." }
        }

        Section {
            title: "Three options"

            LogosSegmentedControl {
                Layout.fillWidth: true
                Layout.maximumWidth: 420
                model: ["Public", "Private", "Shielded"]
                currentIndex: 1
                onActivated: index => currentIndex = index
                Accessible.name: "Visibility"
            }
        }

        Section {
            title: "Four options, at the width it is given"

            LogosSegmentedControl {
                Layout.fillWidth: true
                model: ["Public → Public", "Public → Private", "Private → Public", "Private → Private"]
                onActivated: index => currentIndex = index
                Accessible.name: "Transfer type"
            }
            Caption { text: "A label longer than its share ends in an ellipsis; its full text stays its accessible name." }
        }

        Section {
            title: "At its implicit width"

            LogosSegmentedControl {
                model: ["Day", "Week", "Month"]
                onActivated: index => currentIndex = index
                Accessible.name: "Period"
            }
        }

        Section {
            title: "A disabled option, a disabled control"

            LogosSegmentedControl {
                Layout.fillWidth: true
                Layout.maximumWidth: 420
                model: ["Send", { text: "Receive", enabled: false }, "Bridge"]
                onActivated: index => currentIndex = index
                Accessible.name: "Action"
            }
            LogosSegmentedControl {
                Layout.fillWidth: true
                Layout.maximumWidth: 420
                model: ["Send", "Receive"]
                enabled: false
            }
        }

        Item { Layout.fillHeight: true }
    }
}
