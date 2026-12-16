import QtQuick
import QtQuick.Effects

// A card's shadow from the theme (docs/themes.md, `card`): the layer.effect
// of its background, with `style` the card's Theme.controls group. Set
// layer.enabled only while style.shadow shows: a layer costs a texture.
MultiEffect {
    required property QtObject style

    shadowEnabled: true
    shadowColor: style.shadow
    blurMax: Math.max(1, style.shadowBlur)
    shadowBlur: style.shadowBlur > 0 ? 1 : 0
    shadowVerticalOffset: style.shadowOffset
    autoPaddingEnabled: true
}
