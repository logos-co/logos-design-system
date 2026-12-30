import QtQuick
import QtQuick.Effects

import Logos.Theme

// LogosIcon — a colorized icon image.
//
// Wraps an Image + MultiEffect so the SVG/PNG silhouette is recolored at
// render time without modifying the asset. Extracts the pattern previously
// inlined in LogosIconButton / LogosComboBox / LogosSearchBar / LogosTabButton.
//
// Public API:
//     source     URL of the icon asset (PNG/SVG). Empty renders nothing.
//     color      tint applied via MultiEffect colorization. Default = Theme.palette.text.
//     brightness MultiEffect brightness before colorization. Default 0 (unchanged).
//                It is added to the file's own: 1.0 makes a black silhouette
//                white, but a grey one brighter than its tint
//     contrast   MultiEffect contrast before brightness. Default 0 (unchanged).
//                -1 with brightness 0.5 makes a silhouette of any colour white,
//                so that it shows in exactly its tint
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
//         contrast: -1
//         brightness: 0.5
//         width: 40; height: 40
//     }
Item {
    id: root

    property url   source: ""
    property color color: Theme.palette.text
    property real  brightness: 0
    property real  contrast: 0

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
        source: img
        brightness: root.brightness
        contrast: root.contrast
        colorization: 1.0
        colorizationColor: root.color
    }
}
