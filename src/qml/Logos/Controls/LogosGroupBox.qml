import QtQuick
import QtQuick.Controls

import Logos.Theme
import Logos.Controls

GroupBox {
    id: root

    property color borderColor: Theme.controls.card.groupBox.border
    property color labelColor: Theme.controls.card.groupBox.text

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias backgroundItem: bg
    readonly property alias labelItem: titleLabel

    padding: Theme.spacing.medium
    spacing: Theme.spacing.small

    label: LogosText {
        id: titleLabel
        leftPadding: Theme.spacing.medium
        text: root.title
        color: root.labelColor
        font.weight: Theme.typography.weightBold
        font.pixelSize: Theme.typography.secondaryText
    }

    background: Rectangle {
        id: bg
        y: root.topPadding - root.padding
        height: root.height - y
        color: Theme.controls.card.groupBox.background
        border.color: root.borderColor
        border.width: Theme.controls.card.borderWidth
        radius: Theme.controls.card.radius
    }
}
