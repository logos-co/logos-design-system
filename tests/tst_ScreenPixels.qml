import QtQuick
import QtTest

import Logos.Controls
import LogosTests

// A picture is read at the screen's pixels. Run again at a pixel ratio of 2
// (tests/CMakeLists.txt), where Qt itself multiplies the size an Image asks a
// provider for.
TestCase {
    id: root
    name: "ScreenPixels"
    width: 100
    height: 100
    visible: true
    when: windowShown

    Component {
        id: surface
        LogosSurface { width: 100; height: 100 }
    }

    function initTestCase() {
        const ratio = Number(ThemeTestHelper.environment("LOGOS_TESTS_PIXEL_RATIO"))
        if (ratio > 0)
            compare(Screen.devicePixelRatio, ratio, "the ratio this run is for")
        ThemeTestHelper.addRecordingProvider(root)
    }

    function shown(props) {
        const s = createTemporaryObject(surface, root, props)
        tryCompare(s.pictureItem, "status", Image.Ready)
        return s
    }

    // Qt multiplies the size by the ratio, so the surface doesn't too.
    function test_a_provider_is_asked_for_the_screens_pixels() {
        shown({ picture: "image://recording/picture" })
        compare(ThemeTestHelper.recordedSize(), Qt.size(Screen.width * Screen.devicePixelRatio,
                                                         Screen.height * Screen.devicePixelRatio))
    }

    // A plain file Qt reads at the size it is given: the surface multiplies it.
    function test_a_file_is_read_at_the_screens_pixels() {
        const side = 2 * Screen.width * Screen.devicePixelRatio
        const s = shown({ picture: ThemeTestHelper.pictureUrl("png", side, side, "#C00000", "#0000C0") })
        compare(s.pictureItem.implicitWidth, Screen.width * Screen.devicePixelRatio)
    }
}
