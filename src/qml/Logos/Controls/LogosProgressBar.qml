import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

ProgressBar {
    id: root

    property color trackColor: Theme.controls.progressBar.track
    property color fillColor: Theme.controls.progressBar.fill
    property real trackRadius: Math.min(height / 2, Theme.controls.progressBar.radius)
    property real fillRadius: Math.min(height / 2, Theme.controls.progressBar.radius)

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias backgroundItem: bg
    readonly property alias fillItem: fill

    implicitWidth: Theme.controls.progressBar.width
    implicitHeight: Theme.controls.progressBar.height

    background: Rectangle {
        id: bg
        implicitWidth: root.implicitWidth
        implicitHeight: root.implicitHeight
        radius: root.trackRadius
        color: root.trackColor
    }

    contentItem: Item {
        // The theme's "primary" gradient, unless the app chose fillColor.
        LogosSurface {
            id: fill
            slot: root.enabled && Qt.colorEqual(root.fillColor, Theme.controls.progressBar.fill) ? "primary" : ""
            width: root.indeterminate ? parent.width * 0.3 : root.visualPosition * parent.width
            height: parent.height
            radius: root.fillRadius
            color: root.fillColor

            Binding {
                target: fill
                property: "x"
                value: 0
                when: !root.indeterminate
                restoreMode: Binding.RestoreNone
            }

            SequentialAnimation on x {
                running: root.indeterminate && root.visible
                loops: Animation.Infinite
                NumberAnimation { from: 0; to: root.width - fill.width; duration: 1200 }
                NumberAnimation { from: root.width - fill.width; to: 0; duration: 1200 }
            }
        }
    }
}
