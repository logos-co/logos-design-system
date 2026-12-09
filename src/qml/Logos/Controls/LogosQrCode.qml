import QtQuick

import Logos.Theme

import "qrcodegen.js" as QrGen

// LogosQrCode — a QR code for a string, such as an address to receive at.
//
// Encoded in JavaScript (qrcodegen.js: Project Nayuki's QR Code generator,
// MIT) and drawn as plain rectangles, one per run of dark modules in a row,
// so it needs no native code, image provider, Canvas or shader and renders
// wherever Qt Quick does, the software renderer included. Byte mode, UTF-8,
// up to a version 40 code.
//
// Dark modules on a light plate in every theme: an inverted code doesn't
// scan with many readers. The plate is the item's square (the smaller of its
// width and height), and the code is centred in it at a whole number of
// pixels per module, so its edges stay sharp at any size; the light margin
// round it is at least `quietZone` modules.
//
// Public API:
//     text              what the code holds
//     errorCorrection   LogosQrCode.ErrorCorrection.Low, .Medium (default),
//                       .Quartile or .High
//     quietZone         the light margin, in modules (default 4, as the
//                       standard asks)
//     size              the side it asks for (default Theme.controls.qrCode.size)
//     darkColor         the modules (default black)
//     lightColor        the plate (default white)
//     valid             the text is encoded (read-only); false when it is
//                       empty or too long for a QR code
//     moduleCount       modules per side (read-only; 0 when not valid)
//     moduleSize        pixels per module as drawn (read-only; 0 when it
//                       doesn't fit)
//     fits              the code fits, at one pixel a module or more with its
//                       quiet zone (read-only). When it doesn't, nothing is
//                       drawn: a squeezed code overflows or won't scan. Give
//                       it more room, or a shorter text.
//
// Its accessible name is "QR code" and its description the text; set
// Accessible.name to say what it is for ("Your address as a QR code").
//
// Read-only inspection aliases:
//     plateItem, codeItem
//
// Example:
//     LogosQrCode {
//         Layout.alignment: Qt.AlignHCenter
//         text: account.address
//         Accessible.name: qsTr("Your address as a QR code")
//     }
Item {
    id: root

    enum ErrorCorrection { Low, Medium, Quartile, High }

    property string text: ""
    property int errorCorrection: LogosQrCode.ErrorCorrection.Medium
    property int quietZone: 4
    property int size: Theme.controls.qrCode.size
    property color darkColor: Theme.colors.black
    property color lightColor: Theme.colors.white

    readonly property bool valid: d.matrix !== null
    readonly property int moduleCount: d.matrix ? d.matrix.size : 0
    readonly property int moduleSize: d.moduleSize
    readonly property bool fits: d.moduleSize >= 1

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias plateItem: plate
    readonly property alias codeItem: code

    implicitWidth: size
    implicitHeight: size

    Accessible.role: Accessible.Graphic
    Accessible.name: qsTr("QR code")
    Accessible.description: root.text

    QtObject {
        id: d

        readonly property var matrix: {
            if (root.text.length === 0)
                return null
            try {
                return QrGen.modules(root.text, root.errorCorrection)
            } catch (e) {
                return null
            }
        }

        readonly property int side: Math.floor(Math.min(root.width, root.height))
        readonly property int span: d.matrix ? d.matrix.size + 2 * Math.max(0, root.quietZone) : 0
        // Whole pixels: a fractional module leaves seams a reader takes for edges.
        // 0 when the code and its quiet zone don't fit at one pixel a module.
        readonly property int moduleSize: d.matrix ? Math.floor(d.side / d.span) : 0

        // [x, y, length] for each run of dark modules in a row.
        readonly property var runs: {
            const out = []
            const m = d.matrix
            if (!m)
                return out
            for (let y = 0; y < m.size; ++y) {
                let x = 0
                while (x < m.size) {
                    if (m.bits.charAt(y * m.size + x) !== "1") {
                        ++x
                        continue
                    }
                    const start = x
                    while (x < m.size && m.bits.charAt(y * m.size + x) === "1")
                        ++x
                    out.push([start, y, x - start])
                }
            }
            return out
        }
    }

    Rectangle {
        id: plate
        visible: root.valid && root.fits
        width: d.side
        height: d.side
        x: Math.floor((root.width - d.side) / 2)
        y: Math.floor((root.height - d.side) / 2)
        color: root.lightColor
        radius: Theme.spacing.radiusSmall

        Item {
            id: code
            width: d.moduleSize * root.moduleCount
            height: width
            x: Math.floor((plate.width - width) / 2)
            y: Math.floor((plate.height - height) / 2)

            Repeater {
                model: d.runs

                Rectangle {
                    required property var modelData
                    x: modelData[0] * d.moduleSize
                    y: modelData[1] * d.moduleSize
                    width: modelData[2] * d.moduleSize
                    height: d.moduleSize
                    color: root.darkColor
                    antialiasing: false
                }
            }
        }
    }
}
