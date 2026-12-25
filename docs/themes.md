# Theme files

A theme is one JSON file, `theme.json`, that recolours anything drawn with
`Theme.palette.*`. It is data only: `ThemeStore` parses it in C++ against a
whitelist, and nothing in it is ever evaluated as QML or JavaScript.

```json
{
  "formatVersion": 1,
  "id": "yourname.ocean",
  "name": "Ocean",
  "author": "yourname",
  "mode": "dark",
  "palette": {
    "background": "#0B1E2D",
    "text": "#E6F1FA",
    "primary": "#14786E"
  }
}
```

| Field | Rule |
|---|---|
| `formatVersion` | Required. The whole number `1`. A newer version still loads, reading the keys this one knows. |
| `id` | Required. `<author>.<name>`, lowercase `a-z 0-9 _ -`, at least one dot, up to 64 characters. `dark` is reserved; installing also refuses ids starting `logos.`, and `theme.ini` or ids starting `theme.ini.` (the saved choice and its lock file). |
| `name`, `author` | Required. 1 to 40 characters, without `<`, `>`, `&`, control, format (direction marks, zero-width space), line-break or blank-looking characters (Hangul fillers, the blank braille cell, code points kept for invisible characters to come); the emoji and script joiners U+200C and U+200D are allowed, and at least one character must show. A `name` may not be a built-in theme's (`Dark`), compared without case, spaces, joiners, variation selectors or fullwidth forms; installing refuses the `author` `Logos` the same way. Look-alike letters from other scripts aren't caught: a name or author isn't proof of who made a theme. |
| `mode` | Required. `"dark"` or `"light"`; read by `Theme.isDark`. |
| `palette` | Any of Dark's colour names (`ThemeRegistry.paletteTokens`), each `"#RRGGBB"` or `"#RRGGBBAA"` (alpha last). |
| `gradients` | Optional. See [Gradients](#gradients). |
| `components` | Optional. See [Component styles](#component-styles). |
| `pictures` | Optional. See [Pictures](#pictures). |
| `icons` | Optional. See [Icons](#icons). |

- A dark theme may set only some colours; the rest come from Dark.
- A light theme must set every colour, since Dark's would not fit it.
  `primaryBorder` and `borderTertiaryMuted` can be left out: unless set, they
  follow `primary` and `borderTertiary`.
- `primaryForeground` is the colour of text and icons on `primary` (a primary
  button's label, a checkmark). Unless set, a theme that sets `primary` gets
  black or white, whichever reads better on it (on every stop of a `primary`
  gradient, if it has one).
- Installing is strict: a bad value for a known colour fails it. A file that
  is already installed loads leniently: such a colour is dropped with a
  warning and comes from Dark.
- Unknown colour names and keys are ignored with a warning, so a theme made
  for a newer format still installs. `spacing`, `radius` and `typography` are
  accepted but not applied yet.
- Text must show. Installing fails where `text`, `textSecondary`,
  `textTertiary`, `textSubtle`, `error`, `warning`, `success` or `info` is
  under 2:1 on `background`,
  `backgroundSecondary`, `backgroundTertiary`, `backgroundElevated`,
  `backgroundInset`, `backgroundButton`, `surface`, `surfaceRaised` or
  `surfaceRecessed`; `primary` on `background`; or `primaryForeground` on
  `primary`. Colours a dark theme leaves out are Dark's, read on the
  theme's. (`textMuted` and `textPlaceholder` are dim by design and not
  checked.) Under 2:1 text can't be seen; the 3:1 checks of gradients and
  component styles below warn.
- A colour with alpha is read as it shows: a surface over `background` and
  over the `background` gradient. A `background` with alpha shows whatever
  is behind the window, so it is read over every backdrop, black to white:
  text as bright as some backdrop under it can't be seen.
- An installed file that fails these loads with a warning instead, as a bad
  colour value does.
- Ratios in messages are rounded down: 2.96:1 shows as 2.9:1.
- A result has at most 20 errors and 20 warnings, the last saying how many
  more. A warning names an unknown key with only `A-Z a-z 0-9 _ $ . -`,
  others as `?`, cut at 32 characters.
- Files are limited to 64 KiB; one with a picture may be up to 6 MiB, and
  is held to 64 KiB without it.

## Gradients

A theme may paint two slots with a gradient instead of a colour. The built-in
themes have none, and a theme's gradients are its own: none comes from Dark.

```json
"gradients": {
  "background": { "type": "linear", "angle": 90,
                  "stops": [[0, "#201848"], [1, "#000000"]] },
  "primary":    { "type": "radial", "center": [0.2, 0.3],
                  "stops": [[0, "#FFB36B"], [0.6, "#FF5E8A"], [1, "#C2185B"]] }
}
```

| Slot | Paints | Spans |
|---|---|---|
| `background` | A page, and the parts in the page's colour on top of it: `LogosPageBar`, the panel of `LogosSidePanel`. | The window, so every part painting it lines up. |
| `primary` | A high-emphasis fill: an enabled Primary `LogosButton`, a `LogosSwitch` that is on, the filled part of `LogosSlider` and `LogosProgressBar`. Not where an app gave the control a colour of its own. | The item. |

Everything else stays flat: cards, fields, tabs, menus, a disabled control.
These are the two places apps that theme with gradients use them (a backdrop
and the main action's colour); a gradient on every surface makes them all look
the same.

| Field | Rule |
|---|---|
| `type` | Required. `"linear"` or `"radial"`. |
| `stops` | Required. 2 to 8 `[position, colour]` pairs: position 0 to 1 (a number, or a numeric string), colour as in `palette`. Read in order of position. |
| `angle` | Linear. Degrees: 0 runs left to right, 90 (the default) top to bottom. Not CSS's angles, where 0 points up. |
| `center` | Radial. `[x, y]`, each 0 to 1 of the area; default `[0.5, 0.5]`. |
| `radius` | Radial. A share of the area's longer side, 0.1 to 3; default 1. |

- Set the palette colour under each slot to match it (`background`,
  `primary`): it is what the rest of the UI draws with, what a host's C++
  chrome reads, and what shows where a control isn't drawn with the gradient.
- To let the `background` gradient show through cards and panels, give
  `backgroundSecondary` and the like an alpha (`#RRGGBBAA`).
- A stop with alpha shows the slot's palette colour beneath it: `background`
  under the `background` gradient, `primary` under the `primary` one, not
  whatever is behind the control, nor a control's hover or pressed colour.
  `Theme.gradients` and `brush()` give the stops as drawn, already over it.
  If `background` itself has alpha, what is behind the window still shows
  through it, as it does through a plain page.
- Installing warns where `text` on `background`, or `primaryForeground` on
  `primary`, falls below 3:1 anywhere along the gradient, between its stops
  too, and fails below 2:1 (an installed file loads with a warning). The
  rest of the palette check above is read on the `background` gradient too.
  `primaryForeground` is also checked on the palette's `primary`, which a
  checkbox still fills with, and on the gradient as a hovered or pressed
  `LogosButton` shows it.
- A gradient that can't be drawn (a wrong type, fewer than 2 or more than 8
  stops, a bad colour) fails an install, and is dropped with a warning when an
  installed file loads. Numbers out of range are clamped with a warning. An
  unknown slot is ignored with a warning, so a theme made for a newer format
  still installs.

### Drawing them in QML

`LogosSurface` is an `Item` that draws like a `Rectangle` with `color`,
`radius`, `border.width` and `border.color` (none of Rectangle's other
properties), or with the theme's gradient for its `slot` where there is one:

```qml
LogosSurface {
    anchors.fill: parent
    slot: "background"
    color: Theme.palette.background
}
```

- A view paints the page with it to take the `background` gradient. The page
  bar and side panel follow the page (`followsPage`): they show the gradient
  only while a page in the same view does, so on a page that is still a plain
  `Rectangle` they stay solid.
- Set `color` to the slot's palette colour (`Theme.palette.background` or
  `Theme.palette.primary`): it is what shows without a gradient.
- `stateLayer` is a colour laid over the gradient for hover or press, as
  `LogosButton` does: its label's colour at 8% on hover, black at 20% on
  press.
- `picture` is an image URL drawn over the fill or gradient, inside the
  border and corners, spanning what the gradient spans (the window for
  `background`, else the item), cropped, never stretched. A host sets it to
  its theme's picture ([Showing the picture](#showing-the-picture)). An app
  may set its own image; keeping text over it readable is then the app's
  job, since only a theme's picture is checked.
- `Theme.gradients` is the current theme's gradients by slot, for drawing
  them some other way; `ThemeRegistry.gradientsOf(id)` any theme's.

## Component styles

A theme may restyle a kind of control with `components`: its corners, its
outline and its colours. Sizes stay with density, and layout and behaviour
with the design system. Of the built-in themes, Light and High contrast set
only some of the paginator's colours.

```json
"components": {
  "button": {
    "radius": 999,
    "background": "#2A2148",
    "primary": { "background": "#6B4BFF" }
  }
}
```

- A colour is `#RRGGBB`, `#RRGGBBAA` or a palette colour's name
  (`"surfaceRaised"`), which then follows the theme's palette.
- A key on the kind is for all its variants; one on a variant (`primary`,
  `secondary`) wins for that variant.
- A background the theme sets brings its own hover (its label's colour at 8%
  over it), press (black at 20%) and label (black or white, whichever reads
  there, over the page's gradient too), unless the theme sets those too.
- What a theme leaves out is what the control draws without it, from the
  palette.
- A length is a number of pixels, clamped to its range: `radius` 0–999 (999
  makes a pill), `borderWidth` 0–4. A control given its own `radius` keeps it.
- `borderWidth: 0` takes the outline away at rest only: a focused field,
  text area, spin box, search, combo box or icon button, a segmented
  control with none chosen, and an invalid field, still draw one at least
  `Theme.size.borderWidth` wide.
- Installing warns where a label the theme sets, or a label on a background
  it sets, is under 4.5:1 for text or 3:1 for an icon or a mark, at rest,
  hovered or pressed. Under 2:1 it fails, and an installed file loads with
  a warning. A label on the page, and a translucent background, are checked
  as they show over what they're drawn on: the page (its `background`, and
  each colour along the `background` gradient where there is one), or the
  control's own background for a chosen segment, a spin box's − and +, and
  a menu's hover.
  Their labels are checked again when the theme changes that background,
  even where it leaves the translucent colour itself alone.
- A label the theme derives is checked on every background it shows on,
  including one the theme left alone, such as a list's selected row.
- Placeholders are checked too. They keep the palette's colour: a
  background the theme sets doesn't pick one.
- A background that holds an app's own content (a card's, a group box's, a
  dialog's, a section's card) can't change that content's colour, which is
  the palette's `text`: installing warns where that is under 4.5:1 on it,
  and fails under 2:1.
- Unknown controls and keys are ignored with a warning. A bad value fails an
  install, and is dropped with a warning when an installed file loads, as in
  the palette.

Controls read their styles from `Theme.controls.<kind>`, such as
`Theme.controls.button.secondary.background`. `ThemeStore::components()` and
`ThemeRegistry.components` give what the current theme changes;
`ThemeRegistry.componentsOf(id)` any theme's.

### `button`

| Key | On | Default (Primary / Secondary) |
|---|---|---|
| `radius` | `button` | `Theme.spacing.radiusXlarge` |
| `borderWidth` | `button` | `Theme.size.borderWidth`; while active the outline is never thinner than that |
| `borderActive` | `button` | `overlayOrange`: the outline while hovered, pressed or focused (active) |
| `background` | `button`, `primary`, `secondary` | `primary` / `backgroundSecondary` |
| `backgroundHover` | the same | `primaryHover` / `backgroundMuted` |
| `backgroundPressed` | the same | `primaryPressed` / `background` |
| `border` | the same | its `background` / `border` |
| `text` | the same | `primaryForeground` / `text` |

Where the theme's `primary` gradient paints Primary buttons, their
`background`, `backgroundHover`, `backgroundPressed` and `border` don't show
(installing warns when `primary` sets them); their label is `text` if set,
else `primaryForeground`, and is checked on the gradient at 3:1, at rest,
hovered and pressed, as the gradient's own label is. A disabled button keeps the palette's colours.

### `iconButton`

`LogosIconButton`; its variants are flat ones (`flat`, also
`LogosCopyButton`, `LogosSearchToggle` and the ✕ and ⋯ buttons in other
controls, but a page bar's, which are `navigation.pageBar`'s), `LogosPaginator` (`paginator`: its page cells, its page-size
picker and its arrows) and `LogosInfoButton`
(`info`).

| Key | On | Default |
|---|---|---|
| `radius` | `iconButton`, `paginator` | `Theme.spacing.radiusPill` / `radiusLarge` |
| `borderWidth` | `iconButton`, `paginator` | `Theme.size.borderWidth` |
| `background` | `iconButton`, `paginator` | `backgroundButton` / `surfaceRecessed` (a page cell, the picker) |
| `backgroundHover` | `iconButton` | `backgroundMuted`; also while focused |
| `backgroundPressed` | `iconButton`, `paginator` | `background` / `pressed` |
| `backgroundCurrent` | `paginator` | `surfaceContrast`: the current page's cell |
| `border` | `iconButton`, `paginator`, `info` | `borderStrong` / `borderStrong` / `borderGlyph` (the ring) |
| `borderActive` | `iconButton`, `paginator`, `info` | `overlayOrange`: the outline while hovered, pressed or focused / `overlayOrange`: the focus ring / `text`: the ring while hovered or open |
| `text` | `paginator` | `textMuted`: the page numbers, the picker's text |
| `textCurrent` | `paginator` | `backgroundBlack`: the current page's number |
| `icon` | `iconButton`, `flat`, `paginator`, `info` | `textTertiary` / `textTertiary` / `text` (the arrows on the page, and the picker's chevron) / `textMuted` (the "i") |
| `iconActive` | `flat`, `info` | `text`: a `LogosCopyButton`'s while hovered, pressed or focused / the "i" while hovered or open |

An app's `iconColor` wins. Icons are checked at 3:1.

### `toolButton`

| Key | Default |
|---|---|
| `radius` | `Theme.spacing.radiusSmall` |
| `background` | transparent |
| `backgroundHover` | `surface`; also while focused |
| `backgroundPressed` | `pressed` |
| `borderFocus` | `overlayOrange` |
| `text` | `text` |

### `field`

`LogosTextField`; `LogosTextArea` (`textArea`) and `LogosSpinBox`
(`spinBox`) are its variants. `LogosSearchBar` is `search`.

| Key | On | Default |
|---|---|---|
| `radius` | `field` | `Theme.spacing.radiusSmall`; a spin box's buttons too |
| `borderWidth` | `field` | `Theme.size.borderWidth` |
| `background` | `field` | `backgroundSecondary` |
| `border` | `field`, `textArea`, `spinBox` | `backgroundElevated` / `border` / `border` |
| `borderFocus` | `field`, `textArea` | `overlayOrange` / `primary` |
| `text` | `field` | `text`; a spin box's value |
| `placeholder` | `field` | `textTertiary` |
| `button` | `spinBox` | `surface`: the − and + buttons |
| `buttonPressed` | `spinBox` | `pressed` |
| `buttonText` | `spinBox` | `text`: the − and + |

Invalid input keeps the palette's `error`.

### `search`

`LogosSearchBar`; a flat one (`flat`: `LogosSearchToggle` on a phone, a
section's search) draws no background or border, so its text and icons are
checked on the page. A page bar's open search on a phone is the bar: it
takes `navigation.pageBar`'s colours instead. `LogosSearchBar`'s
`textColor`, `placeholderTextColor` and `iconColor`, and
`LogosSearchToggle`'s `iconColor`, `textColor`, `placeholderTextColor` and
`searchIconColor`, win over these.

| Key | On | Default |
|---|---|---|
| `radius` | `search` | `Theme.spacing.radiusLarge` |
| `borderWidth` | `search` | `Theme.size.borderWidth` |
| `background` | `search` | `background` |
| `border` | `search` | `borderSubtle` |
| `borderFocus` | `search` | `primary` |
| `icon` | `search`, `flat` | `textSecondary`: the magnifier and the clear button |
| `text` | `search`, `flat` | `text` |
| `placeholder` | `search`, `flat` | `textTertiary` |

### `combo`

| Key | Default |
|---|---|
| `radius` | `Theme.spacing.radiusSmall` |
| `borderWidth` | `Theme.size.borderWidth` |
| `background` | `backgroundButton` |
| `backgroundPressed` | `pressed` |
| `border` | `border` |
| `borderFocus` | `overlayOrange` |
| `text` | `text`: the value and the chevron |
| `placeholder` | `textTertiary` |

A disabled combo box keeps the palette's colours.

### `checkbox`

| Key | Default |
|---|---|
| `radius` | `Theme.spacing.radiusSmall`: the box and its focus ring |
| `borderWidth` | `Theme.size.borderWidth` |
| `background` | `surface` |
| `backgroundChecked` | `primary` |
| `border` | `border` |
| `borderFocus` | `focus` |
| `mark` | `primaryForeground`: the check mark, checked at 3:1 |
| `text` | `text`: the label |

### `radio`

| Key | Default |
|---|---|
| `borderWidth` | `Theme.size.borderWidth` |
| `background` | `surface` |
| `border` | `border` |
| `borderFocus` | `focus` |
| `mark` | `primary`: the dot, and the ring while checked |
| `text` | `text`: the label |

### `switch`

`LogosSwitch`; its keys are in `Theme.controls.toggle`.

| Key | Default |
|---|---|
| `radius` | 999: the track, the handle and the focus ring, each at most half its height |
| `borderWidth` | `Theme.size.borderWidth` |
| `track` | `surface` |
| `trackChecked` | `primary` |
| `border` | `border` |
| `borderFocus` | `focus` |
| `handle` | `text` |
| `handleChecked` | `primaryForeground` |
| `text` | `text`: the label |

### `slider`

| Key | Default |
|---|---|
| `radius` | `Theme.spacing.radiusTiny`: the track and its fill |
| `track` | `backgroundSecondary` |
| `fill` | `primary` |
| `handle` | its `fill` |
| `handlePressed` | `primaryPressed` |
| `handleBorder` | `border` |
| `borderFocus` | `overlayOrange`: the handle's outline while focused |

### `progressBar`

| Key | Default |
|---|---|
| `radius` | 999: at most half the bar's height |
| `track` | `backgroundSecondary` |
| `fill` | `primary` |

Where the theme's `primary` gradient paints them, a switch's `trackChecked`
and a slider's or progress bar's `fill` don't show (installing warns when it
sets them; a slider's `handle` still takes its `fill`), and `handleChecked`
is checked on the gradient at 3:1, at rest: a switch has no hover or press
over it.

### `segmented`

| Key | Default |
|---|---|
| `radius` | `Theme.spacing.radiusPill`: the container and the chosen segment's pill |
| `borderWidth` | `Theme.size.borderWidth` |
| `background` | `surfaceRecessed` |
| `backgroundChecked` | `surface`: the pill |
| `border` | `border` |
| `borderFocus` | `focus` |
| `text` | `textSubtle` |
| `textChecked` | `text`: the chosen segment's label |
| `textHover` | `text`: a hovered segment's, on the `background` |

An app's colours (`activeColor`, `trackColorOn`, `fillColor`, `pillColor` and
the like) win, and a disabled control keeps the palette's.

### `tab`

`LogosTabButton` and `LogosTabBar`.

| Key | Default |
|---|---|
| `text` | `textTertiary`: a tab's label and icon |
| `textChecked` | `primary`: the current tab's |
| `indicator` | its `textChecked`: the bar's line under the current tab |
| `track` | `borderHairline`: the bar's line under every tab |
| `borderFocus` | `overlayOrange`: a focused tab's underline |

### `listItem`

`LogosItemDelegate` and `LogosListRow`.

| Key | Default |
|---|---|
| `radius` | 0 |
| `background` | transparent |
| `backgroundHover` | `hover`; also while focused |
| `backgroundPressed` | `pressed` |
| `backgroundSelected` | `primary` at 18% |
| `text` | `text`: the label, a row's title |
| `textSecondary` | `textSecondary`: a row's subtitle, value, icon and chevron |
| `textTertiary` | `textTertiary`: a row's caption |
| `separator` | `borderSubtle`: the line under a row |

A `background` the theme sets brings a `text` that reads on it, but not the
other two, which keep their own colour and are checked. A destructive row
keeps the palette's `error`.

### `menu`

`LogosMenu`, its `LogosMenuItem`s, and a `LogosComboBox`'s list.

| Key | Default |
|---|---|
| `radius` | `Theme.spacing.radiusSmall`: the menu and its items |
| `sheetRadius` | `Theme.spacing.radiusXlarge`: the top corners of a phone's bottom sheet |
| `borderWidth` | `Theme.size.borderWidth` |
| `background` | `backgroundSecondary` |
| `backgroundHover` | `surface`: a highlighted or focused item |
| `border` | `border` |
| `borderFocus` | `overlayOrange`: a focused item's outline |
| `handle` | `borderStrong`: a sheet's drag handle |
| `text` | `text` |

### `table`

`LogosTable`'s header and rows; its selection boxes are `checkbox`.

| Key | Default |
|---|---|
| `headerBackground` | `backgroundInset` at 60%, over `backgroundButton`: the header's cells |
| `headerText` | `textSecondary`, checked on the header's cells over `backgroundButton` |
| `text` | `text`: a cell's |
| `grid` | `borderTertiaryMuted`: the line between rows |
| `backgroundPressed` | `pressed`: a row, under touch |
| `backgroundSelected` | `primary` at 18%: a selected row, under touch |

### `card`

`LogosFrame`; its variants are `LogosGroupBox` (`groupBox`), `LogosTile`
(`tile`) and `LogosStatCard` (`statCard`).

| Key | On | Default |
|---|---|---|
| `radius` | `card`, `tile`, `statCard` | `Theme.spacing.radiusSmall` (also a group box's) / `radiusMedium` / `radiusLarge` |
| `borderWidth` | `card` | `Theme.size.borderWidth`, for all four |
| `background` | `card`, `groupBox`, `tile`, `statCard` | `surface` / transparent / `surface` / `surfaceRaised` |
| `backgroundHover` | `tile`, `statCard` | `surfaceInteractiveHover`: a tile with artwork, an interactive stat card |
| `backgroundPressed` | `tile`, `statCard` | `surfaceRaised` |
| `border` | `card`, `groupBox`, `tile`, `statCard` | `border` / `border` / `borderSubtle` / transparent, which draws none |
| `borderHover` | `tile` | `border` |
| `borderPressed` | `tile` | `borderStrong` |
| `text` | `groupBox`, `tile`, `statCard` | `textSecondary`: the title / `text`: the monogram / `text`: the value |
| `textSecondary` | `statCard` | `textSecondary`: the label |
| `textTertiary` | `statCard` | `textTertiary`: the caption |
| `shadow` | `card`, `tile`, `statCard` | transparent: none |
| `shadowBlur` | the same | 16: its blur, in pixels, 0–64 |
| `shadowOffset` | the same | 4: how far down it falls, in pixels, 0–32 |

A shadow draws its card's background in a layer, which costs a texture per
card; the built-in themes have none. A stat card's severity keeps the
palette's colours.

### `dialog`

`LogosDialog` (and `LogosWarningDialog`); `LogosDrawer` takes its
`background`, `border` and `borderWidth`.

| Key | Default |
|---|---|
| `radius` | `Theme.spacing.radiusLarge` |
| `sheetRadius` | `Theme.spacing.radiusXlarge`: the top corners of a phone's bottom sheet |
| `borderWidth` | `Theme.size.borderWidth`; a full page has none |
| `background` | `backgroundSecondary` |
| `border` | `border` |
| `scrim` | `scrim`: what covers the page behind it |
| `handle` | `borderStrong`: a sheet's drag handle |
| `separator` | `borderSubtle`: the line under a full page's title |
| `text` | `text`: the title |
| `textSecondary` | `textSecondary`: the message, kept like a list's |

### `toolTip`

| Key | Default |
|---|---|
| `radius` | `Theme.spacing.radiusSmall` |
| `background` | `backgroundSecondary`: the bubble and its tail |
| `text` | `text` at 60% |

### `navigation`

`Logos.Layouts`' navigation: `LogosPageBar` (`pageBar`), `LogosPageHeader`,
`LogosSections` (`sections`) and `LogosWizard`'s steps (`wizard`). Its keys
are in `Theme.controls.navigation`.

| Key | On | Default |
|---|---|---|
| `radius` | `navigation` | `Theme.spacing.radiusLarge`: a back button, and a section's row on a desktop |
| `backgroundPressed` | `navigation` | `pressed`: a back button |
| `background` | `pageBar` | `background` |
| `divider` | `pageBar` | `borderSubtle`: the line under the bar |
| `dividerActive` | `pageBar` | `primary`: the line while the bar is a search |
| `icon` | `pageBar` | `textTertiary`: the back arrow, and the bar's 🔍, ✕ and ⋯ |
| `text` | `pageBar` | `text`: the title, and a phone's search query |
| `searchIcon` | `pageBar` | `textSecondary`: a phone's open search's magnifier |
| `placeholder` | `pageBar` | `textTertiary`: a phone's open search's placeholder |
| `backgroundSelected` | `sections` | `backgroundButton`: the current section on a desktop |
| `text` | `sections`, `wizard` | `textTertiary`: a section's / a step's name |
| `textSelected` | `sections` | `text`: the current section's |
| `textHover` | `sections` | `text`: a hovered section's, on the page |
| `card` | `sections` | `surfaceRaised`: the cards holding a phone's list and a section |
| `cardRadius` | `sections` | `Theme.spacing.radiusXlarge` |
| `step` | `wizard` | `border`: a step's bar ahead of the current one |
| `stepDone` | `wizard` | `primary`: a step's bar up to the current one |
| `textCurrent` | `wizard` | `text`: the current step's name |

Where a view paints the theme's `background` gradient on its page, the page
bar continues it; where the page stays solid, so does the bar, in its
`background`. Its arrow and title are checked on both.

## Pictures

A theme may have a background picture, shown under a tint behind the host's
own pages. A shared file carries it inside, as a data URL:

```json
"pictures": {
  "background": {
    "image": "data:image/jpeg;base64,/9j/4AAQSkZJRg…",
    "tint": "#0B1E2D",
    "tintStrength": 0.6
  }
}
```

| Key | Rule |
|---|---|
| `image` | Required. `data:image/jpeg;base64,…` or `data:image/png;base64,…`. |
| `fit` | Optional. Only `"cover"` so far, the default: the picture fills the area, cropped, never stretched. Another value is used as `"cover"`, with a warning. |
| `tint` | Optional. `"#RRGGBB"`, laid over the picture. Unless set, the palette's `background`. |
| `tintStrength` | Optional. 0 to 1, how much of the tint shows; 0 unless set. Raised where text wouldn't read (below). |

- Making one: `python3 -c "import base64,sys; print('data:image/jpeg;base64,' + base64.b64encode(open(sys.argv[1],'rb').read()).decode())" photo.jpg`,
  and paste the line as `image`.
- The base64 must be canonical: whitespace is skipped, but missing padding
  or stray bits fail. The picture must be the format its URL says, read by
  that format's reader only. A PNG's reader sees only the chunks that draw
  it: text, EXIF and animation chunks are dropped unread.
- Limits: the file 6 MiB, the picture at most 3840 pixels a side, a JPEG at
  most 32 scans (every start-of-scan marker in the file counts, a
  thumbnail's too), a PNG's colour profile 64 KiB compressed. These are
  checked from the picture's headers, before it is decoded.
- Text must read on every pixel of the picture. Installing finds the lowest
  `tintStrength`, in steps of 0.01, at which `text` is at least 4.5:1, and
  `textSecondary`, `textTertiary`, `textSubtle`, `error`, `warning`,
  `success` and `info` at least 3:1, on the picture under its tint, and
  raises it to that with a warning, listed first. The same goes for them on
  a see-through page surface over the picture and on a see-through surface
  a style sets for apps' content (a card), for `primary` at 2:1 (a selected
  tab's label), and for the labels of the styles a theme sets
  (`components`) that sit on the page or a see-through surface, hovered and
  pressed too, each at its ratio there. What a theme leaves alone, a whole
  style or a state in one it sets, draws the page's text colours, and its
  labels in them count on their see-through surfaces too (a selected row, a
  hover), at that colour's ratio. The picture is read in up to 64 × 64
  parts, each by its darkest and lightest pixels and those just right of
  and below it (smooth scaling mixes each 2 × 2 block),
  which must all be on the same side of a colour: darker than it, or
  lighter. A colour with alpha is read as drawn over both. Where a colour
  reads less than its ratio on the tint alone, it is held to what it reads
  there. On a bright picture, the mid-tone colours often need more tint
  than `text`.
- When `tint` is set, all of those must show on it alone, each on what it
  sits on: under 2:1 fails installing, as on the page colours. An installed
  file whose tint fails this loads with a warning, and the page's colour as
  its tint. Left out, the tint is the page's colour.
- Installing decodes the picture once (a phone's photo is turned upright)
  and stores its pixels alone, in sRGB, as `<dir>/<id>/background.jpg`:
  no EXIF, location, text or colour profile comes along, and see-through
  parts are laid over `background`. The tint is measured on these pixels,
  and again on the stored copy each time it is shown. It is JPEG at quality 90, lowered in steps to 50 where it wouldn't fit in
  8 MiB; a picture that doesn't fit even then isn't installed.
- The installed `theme.json` names the file instead of carrying it, with
  the tint strength it got and the file's SHA-256. Only these keys are
  kept, and no other slot (with no `background`, no `pictures` at all);
  the file is written without indents, and must stay within 64 KiB:

  ```json
  "pictures": { "background": { "image": "background.jpg", "fit": "cover",
                                "tint": "#0B1E2D", "tintStrength": 0.6, "sha256": "…" } }
  ```

- An installed theme's picture is checked as a file when themes are
  loaded: `background.jpg` only, not a link, a FIFO or a folder, at most 8
  MiB, else the theme loads without it. It isn't decoded until shown.
  `sha256` may be left out in a folder made by hand; when set, a file that
  doesn't match isn't shown. Without it, the file is hashed when themes are
  loaded, and that hash is used the same way: a picture changed after that
  isn't shown until themes are loaded again.
- Apps don't get the picture. `ThemeRegistry.themes` says whether a theme
  has one (`hasPicture`), nothing more; see [Hosting themes](#hosting-themes)
  for the host.
- To see it as a host shows it, run the storybook (`nix run .#storybook`),
  drop the theme file on its window, and open Tokens → Theme picture: the
  picture under its tint, with every page text colour over it.

## Icons

A theme may replace the design system's icons, `LogosIcons.*`, by name.
Each is an SVG, inside the file as a string:

```json
"icons": {
  "check": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\"><path d=\"M20 6 9 17l-5-5\"/></svg>",
  "warning": "<svg …>"
}
```

- Every view that uses `LogosIcons` gets them: the host's, the design
  system's own controls, and apps'. The rest stay the design system's.
- Any `LogosIcons` name may be replaced but the brand marks `github` and
  `logosStorage`, and the artwork (`onboardingBackdrop`). Those are ignored
  with a warning, and so is an unknown name.
- `LogosIcons.unthemed.<name>` is the design system's own icon, whatever
  the theme.
- For app authors: a pack may draw any replaceable icon as any shape, even
  as words. Where an icon alone tells the user something that matters (a
  trust verdict, where a package comes from, a message's delivery, which
  of two buttons confirms), use `LogosIcons.unthemed` or put words beside
  it.
- An icon is one colour: whatever it is painted with, it is drawn in the
  colour of the icon it replaces, so a view's tint or brightness does to it
  what it does to the default. `fill` and `stroke` may be `none`, a colour
  or `currentColor`; left out, a shape is filled, as SVG does. A colour's
  alpha (`rgba(…)`, `#rrggbbaa`) is kept as its opacity.
- It is as large as the icon it replaces (`workspace` is 58 × 50, most
  are 20 or 24 square), in its own proportions.
- Only plain shapes: `<svg>`, `<g>`, `<path>`, `<circle>`, `<ellipse>`,
  `<line>`, `<polyline>`, `<polygon>` and `<rect>`, with their geometry,
  `transform`, `fill`, `stroke`, `stroke-width`, `stroke-linecap`,
  `stroke-linejoin`, `stroke-miterlimit`, `fill-rule`, `opacity`,
  `fill-opacity` and `stroke-opacity`, as attributes or in `style`
  (`transform` as an attribute only). Lengths are plain numbers or `px`,
  and words may be in any case.
- Refused: any other element (`<script>`, `<image>`, `<use>`, `<style>`,
  `<text>`, `<a>`, animation, gradients, masks, filters, nested `<svg>`),
  a paint with `url(…)`, `visibility`, a `transform` in `style` or on the
  `<svg>` itself (renderers place it differently; put it on a `<g>`), a
  colour with a part that isn't a number, a DOCTYPE, an
  entity or a processing instruction, and XML that isn't well-formed.
- Left out unread: `<defs>`, `<title>`, `<desc>`, `<metadata>`, elements of
  other namespaces (an editor's), parts with `display: none`, whatever
  those hold, even a `<script>`, and every other attribute (`id`, `class`,
  event handlers, links). `clip-path`, `mask`, `filter`, markers, dashes,
  `paint-order` and `vector-effect` are left out with a warning, since the
  icon draws differently without them.
- Limits, for each icon: 16 KiB, both as shared and as written again; 256
  elements, 16 levels deep, 2048 path segments and points, numbers within
  ±100000, a `viewBox` (or `width` and `height`) of at most 4096 a side,
  drawn at least a pixel a side at the size of the icon it replaces,
  `transform`s scaling at most 1000 times, each and all together. Every
  shape's outline stays within twice the `viewBox`'s longest side of it,
  after its transforms: curves by their control points, arcs along their
  path. A stroke may reach further; nothing outside the icon is drawn.
- The whole theme, its icons as written again, stays within 64 KiB (a
  picture aside).
- Installing draws each icon once at 48 × 48: one that draws nothing that
  shows (less than 1% of the square) fails it.
- The design system reads each SVG itself and writes it again from what it
  kept, numbers and words only, so none of the shared text reaches Qt SVG,
  which draws it with SVG Tiny 1.2's features only (Qt 6.7 or later). The
  installed `theme.json` holds the icons as written again. A file installed
  or made by hand is read the same way each time themes are loaded, without
  the drawing; an icon it can't use is left out with a warning.
- Apps get a URL for each icon, `image://logos-icons/<key>`, not its SVG:
  `ThemeRegistry.icons` (`Theme.icons`) lists the current theme's by name.
  The key is a hash of what it draws, so a changed icon gets a new URL past
  every image cache. Each engine that imports `Logos.Theme` can show them:
  the design system adds the image provider when it makes that engine's
  `ThemeRegistry`. A host that limits which URLs its views load must let
  `image://logos-icons/` followed by 32 lowercase hex digits through.
- An icon is drawn to fit the size asked for, in its own proportions, at
  most 1024 pixels a side; asked for none, at its own size. It is drawn off
  the GUI thread, so an `Image` shows it a moment after it loads.

## Built-in themes

Two themes ship inside the design system, beside Dark, as theme files in
`src/qml/Logos/Theme/builtin/`:

| id | Name | Mode | What it is |
|---|---|---|---|
| `logos.light` | Light | light | Neutral greys. Its text colours (all but placeholder and muted, which are for hints and disabled text), the accent and the status colours are at least 4.5:1 on `background`, `backgroundSecondary`, `surface` and `surfaceRaised`, and a primary button's white label at least 5.2:1 |
| `logos.high-contrast` | High contrast | dark | Dark's layout on black, with near-white text, light borders, solid status borders and a yellow focus ring. Every text colour, the accent and the status colours are at least 7:1 on those four, body text on every background and surface, hover and pressed included, and a primary button's label is black. It sets only what differs from Dark |

`tst_ThemeRegistry` checks those ratios, so a colour change that breaks one
fails the tests.

- They are listed before any installed theme, with `builtin` true in
  `Theme.themeInfo`, in every view, with or without a `ThemeManager`.
- They can't be removed, and a file with one of their ids can't replace them:
  installing it is refused, and a copy already in a themes directory is
  skipped with a warning.

## Hosting themes

Themes are the host's business; QML can read them but not change them. The
host creates one `Logos::ThemeManager` with its themes directory and gives it
to its own UI only. Basecamp sets it as a context property on its Settings
view; apps' views import `Logos.Theme` too, but never get it.

```cpp
#include <ThemeManager.h>

auto* themes = new Logos::ThemeManager(/* absolute, e.g. <app data>/themes */, this);
view->rootContext()->setContextProperty("themeManager", themes);
```

- `themes->check(url)` reads and validates a local file as `install` does
  and writes nothing, so the host can show it before installing. A picture
  is decoded and measured but not stored, so one that doesn't fit in 8 MiB
  once stored is refused by `install` alone. It returns
  `{ ok, id, name, author, replaces, errors, warnings }`, every key always
  there (`id`, `name` and `author` are `""` if the file wasn't read that
  far). `replaces` is the name of the theme with that id installed in
  `<dir>`, else `""`.
- `themes->startCheck(url)` is `check` off the GUI thread, for the host's
  "add a theme": a large picture takes a good part of a second to decode,
  and the window would stand still meanwhile. The result comes with
  `checked(url, result)`, `check`'s keys; a later call drops an earlier
  one's. It also stores the picture as `install` does, so one that won't fit
  is refused here, and `install` of the same file, unchanged since (its size
  and time), writes what was checked without reading it again: the picture
  is decoded once, off the GUI thread.
- `themes->install(url, replacing)` validates the file again and copies it
  to `<dir>/<id>/theme.json`, its picture beside it as `background.jpg`. A theme with that id installed there is
  replaced only when `replacing` is that id: ask the user first. It refuses
  an id another theme directory already provides, since that copy would keep
  being shown. A folder with that id that isn't a listed theme (one that
  failed to load) is replaced without asking. The theme is listed at once,
  not selected. The folder is built under a hidden name, written to disk,
  and renamed into place, so a link planted in `<dir>` isn't written
  through; a link or junction where the theme's folder goes is refused. A
  theme being replaced is set aside under a hidden name until the new
  folder is in.
- `themes->remove(id)` deletes a theme installed in `<dir>`; themes from other
  directories and Dark can't be removed. Removing the saved theme switches
  to Dark, ending any preview; removing one being previewed ends the
  preview. The folder is
  renamed aside first, so the theme is gone at once, then the files in it
  are deleted: a link is removed, never followed, and a folder inside it is
  left alone. On Linux and macOS this goes through the
  folder as opened, so a link swapped in for it can't redirect it.
- Theme files are read without following a link (an installed one; on
  Windows a junction counts as one) or, on Linux and macOS, waiting on a
  FIFO or device. When the next `ThemeManager` starts on `<dir>`, a theme
  set aside for a new version that didn't get in is put back, and what else
  an install or remove that stopped half way left is deleted the same way.
- `themes->select(id)` switches every QML engine in the process and saves the
  choice in `<dir>/theme.ini` (a failed save is logged; the switch still holds
  until restart), so an isolated instance with its own directory
  keeps its own choice. A `theme.ini` that is a link, a FIFO or a folder, or
  a folder at `theme.ini.lock`, isn't read or written.
- `themes->preview(id)` switches every QML engine without saving, so the
  user can try a theme: `select(id)` keeps it, and `endPreview()` goes back
  to the saved theme, as do a restart and the theme being removed. Selecting
  another theme ends a preview too. `themes->saved()` (`saved` in QML,
  with `savedChanged()`) is the saved theme, whatever is previewed.
- `themes->setDensity(density)` sizes every view's controls for `compact`,
  `comfortable` or `touch` and saves it in the same file; `""` goes back to
  the platform's default (comfortable, or touch on Android and iOS). Apps read
  it as `Theme.density`, and every density, smallest first, as
  `Theme.densities`; see the README. For the host's own setting,
  `themes->densityChoice()` is the saved one, `""` while it follows the
  default, which is `themes->defaultDensity()`; `densityChoiceChanged()`
  says when the choice changes, also where the size stays the same. In QML
  they are the properties `densityChoice` and `defaultDensity`.

### Showing the picture

The picture is for the host's own surfaces: its shell, its Settings, a
theme preview. Never in an app's view, and never behind a dialog, where it
would make a prompt harder to read.

```cpp
Logos::ThemeManager::addPictureProvider(shellView->engine());
```

```qml
LogosSurface {
    anchors.fill: parent
    slot: "background"
    color: Theme.palette.background
    picture: themeManager.picture
}
```

- `LogosSurface` draws it over the page's colour or gradient, spanning the
  window as the gradient does, so each view of a window built from several
  shows its own part of one picture (`placeView`). It is read at the
  screen's pixels, so resizing the window reads nothing again, and never
  cached (below). Qt multiplies the size an `Image` asks a provider for by
  the pixel ratio itself, so for these URLs `LogosSurface` asks for the
  screen's size and Qt makes it its pixels. A C++ host painting the rest of
  the window asks the provider for the screen's pixels too (its size times
  its pixel ratio), and both get the same read.
- Rounded corners are masked with `MultiEffect`, which Qt Quick's software
  renderer doesn't draw (the offscreen platform may use it without a GPU,
  as the Linux test runs do): there a rounded surface shows its colour or
  gradient and its state layer instead of the picture.
- A surface without a picture makes nothing for one.
- Only the host shows the theme's picture: an app's views never get its
  URL, and their engines have no provider to load it.

- `themes->picture()` (`picture` in QML) is the current theme's, as
  `image://logos-theme/<id>/<key>`; empty when it has none. The key changes
  with the file, the tint, its strength and the theme's colours, and an
  older key gets no picture, so an image cache never shows one tinted for
  other colours. `pictureChanged()`
  says when it changes. `pictureOf(id)` is any listed theme's, for a
  preview.
- `addPictureProvider(engine)` lets an engine show those URLs. Add it only
  to the host's own engines, never to one that shows an app's views.
- `cache: false` is needed: Qt keeps one image cache per process and looks
  there before it asks an engine's providers, so a cached picture would
  reach an engine that never got the provider. Which engines get the
  provider decides which views can ask for the picture; it isn't a security
  boundary between code in one process.
- The first request for a size reads the file again, without following a
  link, checks its SHA-256, decodes it as JPEG only, scaled down to cover
  `sourceSize` (never up), and lays the tint over it, raising the strength
  again if a file edited by hand lowered it. It runs off the GUI thread.
  Every later request for that picture at that size gets the same image, so
  its pixels are in memory once however many views show it; views asking
  at once wait for the one read. Each `Image` showing it still makes its
  own GPU texture of it, the screen's pixels: Qt shares a texture only
  through its image cache, which the picture stays out of, and a texture
  belongs to one window anyway. The provider keeps the two sizes last asked for,
  until another theme is shown, or the themes are read again with its file,
  tint or colours changed. A file swapped behind an unchanged `theme.json`
  shows as first read until then; only a size not kept reads it, and
  refuses it. Ask for the screen's pixels
  everywhere to share it: an `Image` sets `sourceSize` to the screen's size,
  which Qt makes pixels for these URLs (as `LogosSurface` does); a direct
  `requestImage` asks for the pixels. A refused
  picture logs a `logos.theme.picture` warning, isn't kept, and shows
  nothing: draw the page's `background` under it.

`Logos::ThemeStore` holds the themes and the current one once per process.
More directories can be added with `ThemeStore::instance()->addDirectory()`;
for a repeated id the directory added first wins, and the built-in themes'
comes before all of them. Each theme lives in a folder
named after its id, `<dir>/<id>/theme.json`; other folders, and linked
folders and files (symlinks, and junctions on Windows), are skipped.

### Reading colours in C++

Widget chrome QML doesn't draw (QSS, `QPalette`, a `QQuickWidget`'s clear
colour) reads the same colours as `Theme.palette`, from the store:

```cpp
#include <ThemeStore.h>

auto* store = Logos::ThemeStore::instance();
auto apply = [w, store] { w->setClearColor(store->color("background")); };
apply();
QObject::connect(store, &Logos::ThemeStore::paletteChanged, w, apply);
```

- `color(token)` is the current theme's colour, Dark's where the theme leaves
  it out; invalid for an unknown token. `palette()` is all of them.
- `palette(id)` resolves any theme the same way, current or not.
- `paletteChanged()` fires on a switch and when the current theme is
  reinstalled with other colours.
- `brush(slot, area, fallback)` is the current theme's gradient for `slot`
  laid over `area`, else `fallback`. Its stops are as drawn, with any alpha
  already laid over the slot's palette colour, so paint with it alone. For
  `background`, pass the whole window, so what C++ paints lines up with QML.
  `gradients()` and `gradientsChanged()` as for the palette.
- `components()` is what the current theme styles (`components(id)` any
  theme's), and `componentsChanged()` fires as `paletteChanged()` does.

### One window from several views

A host that builds one window from several views, as Basecamp's sidebar and
tabs, tells each view where it sits, so the `background` gradient runs across
the window instead of restarting in each view:

```cpp
Logos::ThemeManager::placeView(widget->rootObject(),
                               widget->mapTo(window, QPoint(0, 0)), window->size());
```

Call it again when the view moves or the window resizes. A view that is its
own window needs nothing.

This, the view's width (`followViewWidth`) and whether a page in the view
paints the `background` gradient are kept per QML engine, on its `Theme`. Give
each view its own engine, as Basecamp does; views that share an engine share
them.

Sizes come from the same header, so QSS and widgets use the same numbers as
`Theme.spacing`, `Theme.size` and `Theme.typography`:

```cpp
const int pad = Logos::ThemeStore::metric("spacing.small");          // 8
label->setStyleSheet(QStringLiteral("font-size: %1px;")
    .arg(Logos::ThemeStore::metric("typography.primaryText")));       // 14
```

- `metric(token)` takes `"<group>.<name>"` as QML spells it; 0 for an unknown
  token. `metricTokens()` lists them.
- Only numbers that are the same in every view: a phone's titles and touch's
  badge text change with the view, so they are QML's alone.

Link the design system once per process: a second copy has its own store, so
its views would not follow theme changes. The store detects that and logs a
critical `logos.theme` error.

## Reading the theme in QML

- `Theme.palette` is the current theme's colours; `Theme.currentTheme` its id.
  It is resolved by `ThemeStore`, so it always matches C++'s `color()`.
  Raw colours are `Theme.colors` (`Theme.palette.colors` is the same).
- `ThemeRegistry.paletteOf(id)` is a theme's colours without switching to it,
  for previews.
- `Theme.themeNames` lists Dark, the built-in themes, then every installed
  theme, and `Theme.themeInfo[id]` gives its `name`, `author`, `mode` and
  `builtin` (true for Dark and the built-in themes, which can't be removed).
- If the saved theme is no longer installed, Dark is shown; the choice is
  kept, so the theme comes back with its file.
