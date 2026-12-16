import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls
// LogosButton — a themed push button with optional icons.
//
// A Control that pairs a centered text label with an optional LogosIcon on
// either side of it. The implicit size follows the content, so a button left
// at its natural size fits its own label; a label constrained by an explicit
// width is elided rather than overflowing the button. Colors and border react
// to hover, press, focus, and enabled state (pressed takes priority over
// hover/focus). Cursor reflects enabled state. Joins the Tab focus chain;
// Space/Enter show pressed while held and emit clicked() on release.
//
// Public API:
//     text         button label. Drives the implicit width. Elided with "…"
//                  when the button is narrower than the label.
//     font         label typography. Defaults to the 12px medium step; set
//                  font.pixelSize for a button that carries another step.
//     leadingIcon  IconSpec for the icon before the label (see below).
//     trailingIcon IconSpec for the icon after the label. Both may be set.
//     variant      LogosButton.Variant.Primary or .Secondary (default).
//                  Drives the background and border palette.
//     compact      drops the 44px height floor to 32px and tightens the
//                  padding, for dense chrome (headers, toolbars) where a
//                  full-size button crowds the row; at touch density it stays
//                  at Theme.size.touchTarget. Colors and behaviour are
//                  unchanged. A bool rather than a size enum, so it does not
//                  collide with LogosIconButton's pixel-valued `size`.
//     radius       background corner radius. Default = the theme's, else
//                  Theme.spacing.radiusXlarge (Theme.controls.button.radius).
//     pressed      read-only; true while the mouse is held, or while Space/
//                  Enter is held with keyboard focus (pressed chrome).
//     clicked      signal emitted on mouse click, or on Space/Enter release
//                  while focused.
//
// Colours, corners and outline come from Theme.controls.button, which a
// theme's `components.button` may set (docs/themes.md); by default they are
// the palette's.
//
// IconSpec fields:
//     source     URL of the icon asset. Empty renders nothing.
//     size       icon footprint in px. Default 20.
//     color      tint applied to the icon. Default = the label's colour
//                (Theme.controls.button.<variant>.text). Falls back to
//                textMuted when the button is disabled.
//     brightness MultiEffect brightness before tinting. Default 0.
//
// Read-only inspection aliases (for tests):
//     mouseAreaItem     the MouseArea handling clicks/hover
//     backgroundItem    the background LogosSurface: an enabled Primary
//                       button takes the theme's "primary" gradient
//     labelItem         the text label
//     leadingIconItem   the LogosIcon before the label
//     trailingIconItem  the LogosIcon after the label
//     _backgroundColor  d.backgroundColor; not for app use
//
// Example:
//     LogosButton {
//         text: "Refresh"
//         variant: LogosButton.Variant.Primary
//         leadingIcon.source: LogosIcons.refresh
//         onClicked: model.refresh()
//     }
LogosAbstractButton {
    id: root

    enum Variant { Primary, Secondary }

    component IconSpec: QtObject {
        property url source: ""
        property int size: Theme.controls.button.iconSize
        property real brightness: 0
        property color color: Theme.palette.text

        readonly property bool isVisible: source.toString().length > 0
    }

    property alias text: label.text
    readonly property IconSpec leadingIcon: IconSpec { color: d.foreground }
    readonly property IconSpec trailingIcon: IconSpec { color: d.foreground }
    property real radius: Theme.controls.button.radius
    property int variant: LogosButton.Variant.Secondary
    property bool compact: false

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias backgroundItem: bg
    readonly property alias labelItem: label
    readonly property alias leadingIconItem: iconLeft
    readonly property alias trailingIconItem: iconRight
    readonly property var _backgroundColor: d.backgroundColor

    QtObject {
        id: d
        readonly property real paddingY: root.compact ? Theme.controls.button.compactPaddingY
                                                      : Theme.controls.button.paddingY

        // The variant's colours.
        readonly property QtObject style: root.variant === LogosButton.Variant.Primary
                                          ? Theme.controls.button.primary
                                          : Theme.controls.button.secondary
        readonly property color foreground: style.text

        // focused is treated like hovered (pressed still wins).
        function backgroundColor(enabled, variant, pressed, hovered, focused) {
            if (!enabled)
                return Theme.palette.backgroundMuted
            const s = variant === LogosButton.Variant.Primary ? Theme.controls.button.primary
                                                              : Theme.controls.button.secondary
            if (pressed)
                return s.backgroundPressed
            if (hovered || focused)
                return s.backgroundHover
            return s.background
        }

        // Over a gradient, where a solid fill changes colour: hover tints it
        // with the label's colour, press darkens it. ThemeStore checks the
        // label on both.
        readonly property color stateLayer: {
            const tint = d.foreground
            if (root.pressed)
                return Qt.rgba(0, 0, 0, 0.2)
            if (root.hovered || root.activeFocus)
                return Qt.rgba(tint.r, tint.g, tint.b, 0.08)
            return "transparent"
        }
    }

    // Floors keep short labels ("OK") on a balanced pill, and hold the height
    // steady whether or not the button carries a default-sized (20px) icon;
    // beyond them the content decides. Compact lowers both floors for chrome,
    // except at touch density, where no button is under the touch target.
    implicitWidth: Math.max(compact ? Theme.controls.button.compactMinWidth : Theme.controls.button.minWidth,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(compact ? Theme.controls.button.compactHeight : Theme.controls.button.height,
                             implicitContentHeight + 2 * d.paddingY)
    leftPadding: compact ? Theme.controls.button.compactPaddingX : Theme.controls.button.paddingX
    rightPadding: compact ? Theme.controls.button.compactPaddingX : Theme.controls.button.paddingX
    // A button set shorter than it needs gives up padding evenly, so its
    // label stays centred rather than overflowing its content downwards.
    topPadding: Math.min(d.paddingY, Math.max(0, (height - implicitContentHeight) / 2))
    bottomPadding: topPadding
    font.family: Theme.typography.publicSans
    font.pixelSize: Theme.typography.secondaryText
    font.weight: Theme.typography.weightMedium

    Accessible.name: root.text

    background: LogosSurface {
        id: bg
        slot: root.enabled && root.variant === LogosButton.Variant.Primary ? "primary" : ""
        color: d.backgroundColor(root.enabled, root.variant, root.pressed,
                                 root.hovered, root.activeFocus)
        stateLayer: d.stateLayer
        radius: root.radius
        // A gradient has no edge colour of its own. The ring while active
        // stays, even where a theme sets no outline.
        border.width: root.isActive ? Math.max(Theme.controls.button.borderWidth, Theme.size.borderWidth)
                                    : hasGradient ? 0 : Theme.controls.button.borderWidth
        border.color: {
            if (!root.enabled)
                return Theme.palette.border
            return root.isActive ? Theme.controls.button.borderActive : d.style.border
        }
    }

    contentItem: RowLayout {
        spacing: Theme.spacing.small

        LogosIcon {
            id: iconLeft
            source: root.leadingIcon.source
            color: root.enabled ? root.leadingIcon.color : Theme.palette.textMuted
            visible: root.leadingIcon.isVisible
            Layout.preferredWidth: root.leadingIcon.size
            Layout.preferredHeight: root.leadingIcon.size
            Layout.alignment: Qt.AlignVCenter
            brightness: root.leadingIcon.brightness
        }

        LogosText {
            id: label
            Layout.fillWidth: true
            color: root.enabled ? d.foreground : Theme.palette.textMuted
            font: root.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            Layout.alignment: Qt.AlignVCenter
            elide: Text.ElideRight
        }

        LogosIcon {
            id: iconRight
            source: root.trailingIcon.source
            color: root.enabled ? root.trailingIcon.color : Theme.palette.textMuted
            visible: root.trailingIcon.isVisible
            Layout.preferredWidth: root.trailingIcon.size
            Layout.preferredHeight: root.trailingIcon.size
            Layout.alignment: Qt.AlignVCenter
            brightness: root.trailingIcon.brightness
        }
    }
}
