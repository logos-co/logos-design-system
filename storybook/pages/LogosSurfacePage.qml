import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls
import Logos.Layouts

// The page paints the "background" slot itself, so its page bar follows it.
LogosSurface {
    property string figmaUrl: ""
    property bool designed: false

    slot: "background"
    color: Theme.palette.background

    LogosPageBar {
        id: bar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        title: "LogosSurface"
    }

    ColumnLayout {
        anchors.top: bar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Theme.pageMargin(parent.width)
        spacing: Theme.spacing.xlarge

        LogosText {
            text: "Drawn like a Rectangle, or with the theme's gradient for its slot: \"background\" spans the window, "
                  + "\"primary\" the item. The built-in themes have none; pick “Gradient example” with "
                  + "Next theme. Public API: slot, color, radius, border.width/color, followsPage, stateLayer, "
                  + "hasGradient. Aliases: fillItem, gradientItem."
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.typography.secondaryText
            color: Theme.palette.textSecondary
        }

        LogosText {
            text: "Gradients in this theme: " + (Object.keys(Theme.gradients).join(", ") || "none")
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            color: Theme.palette.text
        }

        ColumnLayout {
            spacing: Theme.spacing.medium
            Layout.fillWidth: true

            LogosText { text: "Controls on \"primary\""; color: Theme.palette.textSecondary }
            Flow {
                Layout.fillWidth: true
                spacing: Theme.spacing.medium
                LogosButton { text: "Install"; variant: LogosButton.Variant.Primary }
                LogosButton { text: "Disabled"; variant: LogosButton.Variant.Primary; enabled: false }
                LogosButton { text: "Secondary" }
                LogosSwitch { text: "On"; checked: true }
            }
            LogosSlider { Layout.fillWidth: true; from: 0; to: 100; value: 60 }
            LogosProgressBar { Layout.fillWidth: true; from: 0; to: 1; value: 0.4 }
        }

        ColumnLayout {
            spacing: Theme.spacing.medium
            Layout.fillWidth: true

            LogosText { text: "Try it"; color: Theme.palette.textSecondary }
            LogosSurface {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.size.controlXLarge * 2
                slot: slotPicker.currentText === "none" ? "" : slotPicker.currentText
                color: Theme.palette.backgroundSecondary
                radius: radiusSlider.value
                border.width: borderSwitch.checked ? Theme.size.borderWidth : 0
                border.color: Theme.palette.border
                stateLayer: hover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent"

                HoverHandler { id: hover }
            }
            Flow {
                Layout.fillWidth: true
                spacing: Theme.spacing.medium
                LogosComboBox {
                    id: slotPicker
                    model: ["primary", "background", "none"]
                }
                LogosSwitch { id: borderSwitch; text: "Border" }
            }
            LogosSlider {
                id: radiusSlider
                Layout.fillWidth: true
                from: 0
                to: Theme.spacing.xxlarge
                value: Theme.spacing.radiusXlarge
            }
        }

        Item { Layout.fillHeight: true }
    }
}
