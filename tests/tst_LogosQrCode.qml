import QtQuick
import QtTest

import Logos.Theme
import Logos.Controls

TestCase {
    id: root
    name: "LogosQrCode"
    width: 400
    height: 400
    // Grabbing an item's image needs a visible TestCase.
    visible: true
    when: windowShown

    Component {
        id: qrComponent
        LogosQrCode {}
    }

    function create(properties) {
        const qr = createTemporaryObject(qrComponent, root, properties || {})
        verify(qr)
        waitForRendering(qr)
        return qr
    }

    // What the drawn code holds, read back from its pixels: one character a
    // module, row by row, "1" for a dark one.
    function readBack(qr) {
        const image = grabImage(qr)
        const code = qr.codeItem.mapToItem(qr, 0, 0)
        const step = qr.moduleSize
        let bits = ""
        for (let y = 0; y < qr.moduleCount; ++y) {
            for (let x = 0; x < qr.moduleCount; ++x) {
                const pixel = image.pixel(Math.floor(code.x + (x + 0.5) * step),
                                          Math.floor(code.y + (y + 0.5) * step))
                bits += pixel.r < 0.5 ? "1" : "0"
            }
        }
        return bits
    }

    // Project Nayuki's reference encoder (Python qrcodegen 1.8.0, byte mode,
    // no ECC boost) for the same input.
    function test_matches_the_reference_encoder_data() {
        return [
            { tag: "short, medium", text: "Logos", level: LogosQrCode.ErrorCorrection.Medium, size: 21,
              bits: "111111101001101111111100000100111001000001101110100000101011101101110101010101011101101110101010101011101100000101111001000001111111101010101111111000000001001100000000100010111101011111001011110011011100101010110010111111001110110010011000010011010000101100101000111000000000000001110111001111111111101000110000110100000100011100100010101110101101001110001101110100011100001011101110100111001110100100000100100011000000111111101100111001001" },
            { tag: "short, high", text: "Logos", level: LogosQrCode.ErrorCorrection.High, size: 21,
              bits: "111111100001001111111100000100101001000001101110101101001011101101110101110001011101101110100000101011101100000100110001000001111111101010101111111000000000110100000000000110110111000001100011111010100011111000101010110110100100011100101011110111110100010110101111110111000000000001100011001111111111101001011001000100000100010111001111101110101001110011011101110101011100010000101110100011101110011100000100001010111111111111100000101111000" },
            { tag: "key, medium", text: "8552fc20a1b2c3d4e5f60718293a4b5c6d7e8f9087c02a", level: LogosQrCode.ErrorCorrection.Medium, size: 33,
              bits: "111111100100110011010111101111111100000100001011101000000001000001101110101100010111100101101011101101110101000001110001010001011101101110101011000100100101101011101100000101010010111001000101000001111111101010101010101010101111111000000001100100100000110100000000101111100111010111101010101111100011010010010001000010101011101101001010100000000110100100101111110100101001010101100011111110100101011010110100000100100100000011010001010010100111110001101111101111001000110000110000110110000110100000111000000011010011101100000100110100101100011001111000010011001110011011001101011010011101101111010111110100010111000010100011100110010001101110001111001100100111111001110000010110001110100111000111101011110001101100101011001111101010101100101110101110000101000100010000001101100100101010111101101101101000010111100010111110011000000001101000000011100100010101111111100000001110101101101010010100000101110111100001111100011110101110101011000000100100111110010101110101000100110001111100111101101110101101011001110110111001100100000100000100010111111001110100111111101110000011111000100001010" },
        ]
    }

    function test_matches_the_reference_encoder(data) {
        const qr = create({ text: data.text, errorCorrection: data.level, size: 330 })
        verify(qr.valid)
        compare(qr.moduleCount, data.size)
        compare(readBack(qr), data.bits)
    }

    function test_defaults() {
        const qr = create()
        compare(qr.text, "")
        compare(qr.errorCorrection, LogosQrCode.ErrorCorrection.Medium)
        compare(qr.quietZone, 4)
        compare(qr.implicitWidth, Theme.controls.qrCode.size)
        compare(qr.implicitHeight, Theme.controls.qrCode.size)
        verify(qr.plateItem)
        verify(qr.codeItem)
    }

    function test_empty_text_is_not_valid() {
        const qr = create()
        verify(!qr.valid)
        compare(qr.moduleCount, 0)
        compare(qr.moduleSize, 0)
        verify(!qr.plateItem.visible)
        // Keeps its place in a layout.
        compare(qr.width, Theme.controls.qrCode.size)
    }

    function test_too_long_text_is_not_valid() {
        let text = ""
        while (text.length < 2400)
            text += "0123456789"
        const qr = create({ text: text })
        verify(!qr.valid)
    }

    function test_longest_codes_still_encode() {
        let text = ""
        while (text.length < 2300)
            text += "0123456789"
        const qr = create({ text: text, errorCorrection: LogosQrCode.ErrorCorrection.Low })
        verify(qr.valid)
        verify(qr.moduleCount > 150 && qr.moduleCount <= 177, "modules " + qr.moduleCount)
    }

    function test_utf8_text_encodes() {
        const qr = create({ text: "LEZ → L1 · Grüße" })
        verify(qr.valid)
    }

    function test_text_change_reencodes() {
        const qr = create({ text: "a" })
        compare(qr.moduleCount, 21)
        qr.text = "8552fc20a1b2c3d4e5f60718293a4b5c6d7e8f9087c02a"
        compare(qr.moduleCount, 33)
    }

    // ---- Geometry ----

    function test_whole_pixel_modules_and_quiet_zone() {
        const qr = create({ text: "Logos", size: 200 })
        // 21 modules and 4 + 4 of margin: 200 / 29 → 6 px a module.
        compare(qr.moduleSize, 6)
        compare(qr.codeItem.width, 6 * 21)
        const margin = qr.codeItem.x
        verify(margin >= 4 * qr.moduleSize, "margin " + margin)
        compare(qr.codeItem.x, qr.codeItem.y)
        compare(Math.round(qr.codeItem.x), qr.codeItem.x)
    }

    function test_plate_is_the_square_of_the_item() {
        const qr = create({ text: "Logos", width: 300, height: 200 })
        compare(qr.plateItem.width, 200)
        compare(qr.plateItem.height, 200)
        compare(qr.plateItem.x, 50)
        compare(qr.plateItem.y, 0)
    }

    function test_scales_with_its_size() {
        const qr = create({ text: "Logos", size: 120 })
        const small = qr.moduleSize
        qr.size = 360
        compare(qr.moduleSize, Math.floor(360 / 29))
        verify(qr.moduleSize > small)
    }

    function test_quiet_zone_widens_the_margin() {
        const qr = create({ text: "Logos", size: 200, quietZone: 8 })
        // 21 + 16 = 37 modules across 200 px.
        compare(qr.moduleSize, 5)
        verify(qr.codeItem.x >= 8 * 5)
    }

    function test_light_plate_dark_modules_in_every_theme() {
        const qr = create({ text: "Logos" })
        compare(qr.plateItem.color, Theme.colors.white)
        const image = grabImage(qr)
        // The top-left finder pattern's corner module is dark.
        const code = qr.codeItem.mapToItem(qr, 0, 0)
        const dark = image.pixel(code.x + 1, code.y + 1)
        verify(dark.r < 0.1 && dark.g < 0.1 && dark.b < 0.1)
        // Its quiet zone is light.
        const light = image.pixel(code.x - qr.moduleSize, code.y - qr.moduleSize)
        verify(light.r > 0.9 && light.g > 0.9 && light.b > 0.9)
    }

    // ---- Accessibility ----

    function test_accessible() {
        const qr = create({ text: "abc" })
        compare(qr.Accessible.role, Accessible.Graphic)
        compare(qr.Accessible.name, "QR code")
        compare(qr.Accessible.description, "abc")
    }
}
