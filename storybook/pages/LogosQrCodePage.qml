import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

// Catalog page for LogosQrCode.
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

    readonly property string address: "8552fc20a1b2c3d4e5f60718293a4b5c6d7e8f9087c02a"

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: Theme.spacing.xxlarge
        spacing: Theme.spacing.xxlarge

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.spacing.tiny

            LogosText {
                text: "LogosQrCode"
                font.pixelSize: Theme.typography.titleText
                font.weight: Theme.typography.weightBold
                color: Theme.palette.text
            }
            LogosText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "Public API: text, errorCorrection, quietZone, size, darkColor, lightColor, valid, moduleCount, moduleSize, fits"
                font.pixelSize: Theme.typography.secondaryText
                color: Theme.palette.textSecondary
            }
            Caption {
                text: "Encoded in JavaScript (Project Nayuki's QR Code generator, MIT) and drawn as rectangles: "
                      + "no native code, Canvas or shader. Dark on a light plate in every theme, whole pixels per module."
            }
        }

        Section {
            title: "An address to receive at"

            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Theme.spacing.medium

                LogosQrCode {
                    Layout.alignment: Qt.AlignHCenter
                    text: address
                    Accessible.name: "Your address as a QR code"
                }
                LogosCopyableText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "8552fc20…87c02a"
                    copyText: address
                }
            }
        }

        Section {
            title: "Sizes"

            Flow {
                Layout.fillWidth: true
                spacing: Theme.spacing.large

                LogosQrCode { text: address; size: Theme.size.controlXLarge * 2 }
                LogosQrCode { text: address; size: Theme.size.controlXLarge * 3 }
                LogosQrCode { text: address }
            }
            Caption { text: "88, 132 and the default " + Theme.controls.qrCode.size + " px. The code is centred at whole pixels per module, so it stays sharp." }
        }

        Section {
            title: "Error correction"

            Flow {
                Layout.fillWidth: true
                spacing: Theme.spacing.large

                Repeater {
                    model: [
                        { name: "Low", level: LogosQrCode.ErrorCorrection.Low },
                        { name: "Medium", level: LogosQrCode.ErrorCorrection.Medium },
                        { name: "Quartile", level: LogosQrCode.ErrorCorrection.Quartile },
                        { name: "High", level: LogosQrCode.ErrorCorrection.High }
                    ]
                    ColumnLayout {
                        required property var modelData
                        spacing: Theme.spacing.small
                        LogosQrCode {
                            id: leveled
                            text: address
                            size: Theme.size.controlXLarge * 3
                            errorCorrection: modelData.level
                        }
                        Caption {
                            Layout.fillWidth: false
                            text: modelData.name + ", " + leveled.moduleCount + " × " + leveled.moduleCount
                        }
                    }
                }
            }
        }

        Section {
            title: "Nothing to encode"

            LogosQrCode { size: Theme.size.controlXLarge * 2 }
            Caption { text: "Empty, or too long for a QR code: valid is false and nothing is drawn; the item keeps its size." }
        }

        Item { Layout.fillHeight: true }
    }
}
