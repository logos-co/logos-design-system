import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

// The current theme's background picture under its tint, as a host shows it
// behind its own pages, with every page text colour over it. Drop a theme
// file on the window to install one.
Rectangle {
    property string figmaUrl: ""

    color: Theme.palette.background

    Image {
        id: picture

        anchors.fill: parent
        source: themeManager.picture
        // In steps, so resizing the window doesn't ask for it at every pixel.
        sourceSize: Qt.size(Math.ceil(width / 256) * 256, Math.ceil(height / 256) * 256)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        // Qt's cache is shared with every engine in the process.
        cache: false
        visible: status === Image.Ready
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.spacing.xxlarge
        spacing: Theme.spacing.large

        LogosText {
            text: "Theme picture"
            font.pixelSize: Theme.typography.titleText
            font.weight: Theme.typography.weightBold
            color: Theme.palette.text
        }
        LogosText {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.typography.secondaryText
            color: Theme.palette.textSecondary
            text: String(themeManager.picture) === ""
                  ? "This theme has no picture. Drop a theme file with one on this window to install it."
                  : picture.status === Image.Error
                    ? "The picture was refused when shown; the log says why."
                    : "Under its tint, as Basecamp will show it. Each colour below must read on all of it."
        }
        Repeater {
            model: ["text", "textSecondary", "textTertiary", "textSubtle", "error", "warning", "success", "info"]
            delegate: LogosText {
                required property string modelData
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: modelData + ": the quick brown fox jumps over the lazy dog"
                font.pixelSize: Theme.typography.primaryText
                color: Theme.palette[modelData]
            }
        }
        RowLayout {
            spacing: Theme.spacing.medium
            LogosButton {
                text: "Primary"
                variant: LogosButton.Variant.Primary
            }
            LogosButton {
                text: "Secondary"
            }
        }
        Item {
            Layout.fillHeight: true
        }
    }
}
