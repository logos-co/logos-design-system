import QtQuick
import QtTest

import Logos.Theme
import Logos.Controls
import "qrc:/qt/qml/Logos/Controls/qrcodegen.js" as QrGen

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
            // High from version 8 on is where a wrong block table first shows.
            { tag: "payment URI, high, version 8", text: "ethereum:0x52908400098527886E0F7030069857D2E4169EE7@1?value=2.014e18",
              level: LogosQrCode.ErrorCorrection.High, size: 49,
              bits: "1111111011101010100100111010100111000100101111111100000101101101011001100110111110010111110100000110111010110100011010101110011011011100011010111011011101001101111010010101110011110011001001011101101110100111111101011011111110111100110000101110110000010111100101010001000100100101011100010000011111111010101010101010101010101010101010101111111000000001000000111001110001101011101101100000000000111010101101000110011111110010010011001111001111011000001111111100100000011000001011101001001010011000100110010001010011011010001010100101010000101001000001101010111000101010000100001110111100011010011001000110101011101010100100011010111001111010110010111100111011011110000110100100000101010110000111000000010111100000001001001111100101011111001110001010111101111011101110100101110001110100011010101101111100111011011110011111101001100101110010100011111101101111100011111101101110010000101110011110100110010011001101110001011000011100001111111000101000001110010011010010111010101101001111101110001111110000100111001011010011011111001000001010101100000000101110111110011000101011001000011011111100010011001111111010111011101111111101111001000101000010101101000100001000100101000110010110101010100010110111101010010000101101101010111100010001100101101010010001000110101100110001001101001111100101110101101111101010001111101111100010010110101111010010000011100110001110000010011011000111111001001111110001000110111100100100100010101111000101000000001101111101110110000001011110001110011101101110010001110110001110100111101011111010101001000001111110111010010100100110001011000010011010100110100001111100000111100101010110110111010010100111000000001010010100011000101010100101001001101001001101010001001001111011000110110101111011001110011110111000111011100010100000101000100110011000110010011000001011000000001001001110111110110001100001111100011000000000101100101100101001000111011110011100101111011100101011110011000010111000011111111111110111000001111010000110101001111000100000111110011011111101010000110111111000000000000111111000100001000111001110110011000100101111111000000011000011101010001110011100101011001100000100110010110101110001101111001011110001000010111010110101111000011111100100000011011111111011011101010001111110001010111101101001001010001101101110101000001101111010110000110010111011110101110000010011101110100001100011111111100111010010011111111001011010100000101000111001001000110000111" },
        ]
    }

    function test_matches_the_reference_encoder(data) {
        const qr = create({ text: data.text, errorCorrection: data.level, size: 330 })
        verify(qr.valid)
        compare(qr.moduleCount, data.size)
        compare(readBack(qr), data.bits)
    }

    // The encoder's tables against Project Nayuki's Python qrcodegen 1.8.0
    // (QrCode._ECC_CODEWORDS_PER_BLOCK, _NUM_ERROR_CORRECTION_BLOCKS and
    // _get_num_data_codewords), all 40 versions at each level.
    function test_tables_match_the_reference_data() {
        return [
            { tag: "Low", level: LogosQrCode.ErrorCorrection.Low,
              eccPerBlock: [7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24, 28, 30, 28, 28, 28, 28, 30, 30, 26, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
              blocks: [1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4, 4, 4, 4, 6, 6, 6, 6, 7, 8, 8, 9, 9, 10, 12, 12, 12, 13, 14, 15, 16, 17, 18, 19, 19, 20, 21, 22, 24, 25],
              dataCodewords: [19, 34, 55, 80, 108, 136, 156, 194, 232, 274, 324, 370, 428, 461, 523, 589, 647, 721, 795, 861, 932, 1006, 1094, 1174, 1276, 1370, 1468, 1531, 1631, 1735, 1843, 1955, 2071, 2191, 2306, 2434, 2566, 2702, 2812, 2956] },
            { tag: "Medium", level: LogosQrCode.ErrorCorrection.Medium,
              eccPerBlock: [10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26, 26, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28],
              blocks: [1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10, 10, 11, 13, 14, 16, 17, 17, 18, 20, 21, 23, 25, 26, 28, 29, 31, 33, 35, 37, 38, 40, 43, 45, 47, 49],
              dataCodewords: [16, 28, 44, 64, 86, 108, 124, 154, 182, 216, 254, 290, 334, 365, 415, 453, 507, 563, 627, 669, 714, 782, 860, 914, 1000, 1062, 1128, 1193, 1267, 1373, 1455, 1541, 1631, 1725, 1812, 1914, 1992, 2102, 2216, 2334] },
            { tag: "Quartile", level: LogosQrCode.ErrorCorrection.Quartile,
              eccPerBlock: [13, 22, 18, 26, 18, 24, 18, 22, 20, 24, 28, 26, 24, 20, 30, 24, 28, 28, 26, 30, 28, 30, 30, 30, 30, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
              blocks: [1, 1, 2, 2, 4, 4, 6, 6, 8, 8, 8, 10, 12, 16, 12, 17, 16, 18, 21, 20, 23, 23, 25, 27, 29, 34, 34, 35, 38, 40, 43, 45, 48, 51, 53, 56, 59, 62, 65, 68],
              dataCodewords: [13, 22, 34, 48, 62, 76, 88, 110, 132, 154, 180, 206, 244, 261, 295, 325, 367, 397, 445, 485, 512, 568, 614, 664, 718, 754, 808, 871, 911, 985, 1033, 1115, 1171, 1231, 1286, 1354, 1426, 1502, 1582, 1666] },
            { tag: "High", level: LogosQrCode.ErrorCorrection.High,
              eccPerBlock: [17, 28, 22, 16, 22, 28, 26, 26, 24, 28, 24, 28, 22, 24, 24, 30, 28, 28, 26, 28, 30, 24, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
              blocks: [1, 1, 2, 4, 4, 4, 5, 6, 8, 8, 11, 11, 16, 16, 18, 16, 19, 21, 25, 25, 25, 34, 30, 32, 35, 37, 40, 42, 45, 48, 51, 54, 57, 60, 63, 66, 70, 74, 77, 81],
              dataCodewords: [9, 16, 26, 36, 46, 60, 66, 86, 100, 122, 140, 158, 180, 197, 223, 253, 283, 313, 341, 385, 406, 442, 464, 514, 538, 596, 628, 661, 701, 745, 793, 845, 901, 961, 986, 1054, 1096, 1142, 1222, 1276] },
        ]
    }

    function test_tables_match_the_reference(data) {
        const ecl = data.level
        for (let version = 1; version <= 40; ++version) {
            compare(QrGen.ECC_CODEWORDS_PER_BLOCK[ecl][version], data.eccPerBlock[version - 1],
                    "ECC codewords per block, version " + version)
            compare(QrGen.NUM_ERROR_CORRECTION_BLOCKS[ecl][version], data.blocks[version - 1],
                    "error correction blocks, version " + version)
            compare(QrGen.getNumDataCodewords(version, ecl), data.dataCodewords[version - 1],
                    "data codewords, version " + version)
        }
    }

    // 1273 bytes is High's byte-mode capacity at version 40.
    function test_high_holds_its_full_capacity() {
        let text = ""
        while (text.length < 1273)
            text += "0123456789"
        text = text.substring(0, 1273)
        const qr = create({ text: text, errorCorrection: LogosQrCode.ErrorCorrection.High })
        verify(qr.valid)
        compare(qr.moduleCount, 177)
        qr.text = text + "0"
        verify(!qr.valid)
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

    function test_hidden_when_it_does_not_fit() {
        // 21 modules and 4 + 4 of margin need 29 px at one pixel a module.
        const qr = create({ text: "Logos", size: 28 })
        verify(qr.valid)
        verify(!qr.fits)
        compare(qr.moduleSize, 0)
        verify(!qr.plateItem.visible)
        compare(qr.codeItem.width, 0)
        qr.size = 29
        verify(qr.fits)
        compare(qr.moduleSize, 1)
        verify(qr.plateItem.visible)
        verify(qr.codeItem.width <= qr.plateItem.width)
    }

    function test_longest_code_hidden_in_a_small_box() {
        // A long text makes a code well over 112 modules wide: it can't be drawn in 120 px.
        const qr = create({ text: "x".repeat(1200), errorCorrection: LogosQrCode.ErrorCorrection.Low, size: 120 })
        verify(qr.valid)
        verify(!qr.fits)
        verify(!qr.plateItem.visible)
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
