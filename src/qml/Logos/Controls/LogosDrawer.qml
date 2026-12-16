import QtQuick
import QtQuick.Controls

import Logos.Theme

Drawer {
    id: root

    property color borderColor: Theme.controls.dialog.border
    property color backgroundColor: Theme.controls.dialog.background

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias backgroundItem: bg

    background: Rectangle {
        id: bg
        color: root.backgroundColor
        border.color: root.borderColor
        border.width: Theme.controls.dialog.borderWidth
    }
}
