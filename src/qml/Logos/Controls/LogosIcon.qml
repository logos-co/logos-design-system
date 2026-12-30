import QtQuick
import QtQuick.Controls.impl
import QtQuick.Effects

import Logos.Theme

// LogosIcon — a colorized icon image.
//
// Wraps an Image + MultiEffect so the SVG/PNG silhouette is recolored at
// render time without modifying the asset. LogosIconButton, LogosComboBox,
// LogosSearchBar and LogosTabButton have theirs from here.
//
// Qt Quick's software renderer draws no effect. There Qt's own IconImage paints
// the silhouette in `color` itself, whatever its `brightness`: brighter than
// the effect does it, which keeps how dark the file is, unless the file is
// white. Basecamp and its apps always draw that way on Linux.
//
// Public API:
//     source     URL of the icon asset (PNG/SVG). Empty renders nothing.
//     color      tint applied via MultiEffect colorization. Default = Theme.palette.text.
//     brightness MultiEffect brightness before colorization. Default 0 (unchanged).
//                Set to 1.0 to normalize black/grey third-party silhouettes before
//                tinting
//
// Read-only inspection aliases:
//     imageItem    the underlying Image (hidden; source of the effect)
//     effectItem   the MultiEffect doing the colorization
//
// Sizing: control the icon's footprint by setting width/height (or letting
// the parent layout). The default implicit size is 20×20 to match the
// existing inline call sites. sourceSize is auto-2× the rendered size for
// hidpi sharpness — no configuration needed.
//
// Example:
//     LogosIcon {
//         source: LogosIcons.refresh
//         color: Theme.palette.accentOrange
//         width: 24; height: 24
//     }
//
//     // Third-party / package icon on a colored tile:
//     LogosIcon {
//         source: appData.iconUrl
//         color: Theme.palette.text
//         brightness: 1.0
//         width: 40; height: 40
//     }
Item {
    id: root

    property url   source: ""
    property color color: Theme.palette.text
    property real  brightness: 0

    readonly property alias imageItem: img
    readonly property alias effectItem: effect

    implicitWidth: Theme.controls.icon.size
    implicitHeight: Theme.controls.icon.size

    Image {
        id: img
        anchors.fill: parent
        source: root.source
        sourceSize: Qt.size(Math.max(1, parent.width * 2),
                            Math.max(1, parent.height * 2))
        fillMode: Image.PreserveAspectFit
        visible: false
    }

    MultiEffect {
        id: effect
        anchors.fill: img
        visible: !painted.visible
        source: img
        brightness: root.brightness
        colorization: 1.0
        colorizationColor: root.color
    }

    IconImage {
        id: painted
        anchors.fill: img
        // Only a picture that `img` could read: after one that it cannot, this
        // item keeps the old one, or shows the next one in another size.
        visible: GraphicsInfo.api === GraphicsInfo.Software && img.status === Image.Ready
        source: visible ? root.source : ""
        sourceSize: img.sourceSize
        fillMode: img.fillMode
        color: root.color
    }
}
