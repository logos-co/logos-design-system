import QtQuick

// Each control's own dimensions. Values shared between controls come from
// Sizes and Spacing; the rest are the control's own. Strokes are read from
// Theme.size directly.
//
// Density scales tappable controls (0.85 compact, 1 comfortable, 1.2 touch),
// and under `touch` none is smaller than size.touchTarget. Comfortable is
// the desktop's values.
//
// A kind of control a theme may style (its `components`, docs/themes.md) has
// its corners, outline and colours here too: the theme's, else the defaults
// below, which ThemeStore's table repeats (tst_ThemeComponents checks).
QtObject {
    id: tokens

    required property Sizes size
    required property Spacing spacing
    required property string density
    required property bool touch
    required property var palette
    // What the current theme's styles change (ThemeStore::components()).
    required property var components

    // Internal. A property only because a QtObject can't hold child objects.
    readonly property QtObject _d: QtObject {
        id: d

        readonly property real scale: tokens.density === "compact" ? 0.85
                                    : tokens.density === "touch" ? 1.2 : 1

        function tappable(px) {
            const scaled = Math.round(px * d.scale)
            return tokens.touch ? Math.max(tokens.size.touchTarget, scaled) : scaled
        }

        function padding(px) {
            return Math.round(px * d.scale)
        }

        function alpha(c, a) {
            return Qt.rgba(c.r, c.g, c.b, a)
        }

        // The theme's style for `key`, else `fallback`.
        function style(kind, variant, key, fallback) {
            let group = tokens.components[kind]
            if (group && variant)
                group = group[variant]
            return group && group[key] !== undefined ? group[key] : fallback
        }
    }

    readonly property QtObject artwork: QtObject {
        readonly property int size: tokens.size.controlLarge
    }

    readonly property QtObject badge: QtObject {
        readonly property int iconSize: tokens.size.iconXSmall
        readonly property int fontSize: 11
        readonly property real letterSpacing: 0.22
    }

    readonly property QtObject browserTab: QtObject {
        readonly property int height: d.tappable(34)
        // A tab's width in a full bar and in one with room, the gap after it included.
        readonly property int minWidth: tokens.touch ? 120 : 72
        readonly property int maxWidth: 240
        readonly property int gap: 2
        readonly property int paddingX: d.padding(tokens.spacing.small)
        readonly property int spacing: tokens.spacing.small
        readonly property int iconSize: tokens.size.iconSmall
        // Beside an icon; with less room there is only the icon.
        readonly property int titleMinWidth: 24
        // The ×, its hover fill as large, in the middle of what takes the click.
        readonly property int closeSize: tokens.size.iconSmall
        readonly property int closeTarget: tokens.touch ? tokens.size.touchTarget : 26
        // The bar's.
        readonly property color background: d.style("browserTab", "", "background", tokens.palette.backgroundSecondary)
        readonly property color backgroundHover: d.style("browserTab", "", "backgroundHover", tokens.palette.backgroundTertiary)
        // The current tab's: the page's, which it is part of.
        readonly property color backgroundCurrent: d.style("browserTab", "", "backgroundCurrent", tokens.palette.background)
        // The bar's lower line.
        readonly property color border: d.style("browserTab", "", "border", tokens.palette.border)
        // The ring in a focused tab.
        readonly property color borderFocus: d.style("browserTab", "", "borderFocus", tokens.palette.focus)
        // The line along the current tab's upper edge.
        readonly property color indicator: d.style("browserTab", "", "indicator", tokens.palette.primary)
        readonly property real indicatorHeight: d.style("browserTab", "", "indicatorHeight", 2)
        // A title, the × and the +.
        readonly property color text: d.style("browserTab", "", "text", tokens.palette.textSecondary)
        // The × or + under the pointer.
        readonly property color textHover: d.style("browserTab", "", "textHover", tokens.palette.text)
        // The current tab's title.
        readonly property color textCurrent: d.style("browserTab", "", "textCurrent", tokens.palette.text)
    }

    readonly property QtObject browserTabBar: QtObject {
        // Over the tabs, which stand on the bar's lower edge.
        readonly property int paddingTop: 6
        readonly property int paddingX: tokens.spacing.small
        readonly property int newTabWidth: d.tappable(tokens.size.controlMedium)
        readonly property int newTabHeight: d.tappable(tokens.size.controlSmall)
        readonly property int newTabFontSize: 22
    }

    readonly property QtObject button: QtObject {
        readonly property int height: d.tappable(tokens.size.controlXLarge)
        readonly property int compactHeight: d.tappable(tokens.size.controlSmall)
        readonly property int paddingX: d.padding(tokens.spacing.large)
        readonly property int compactPaddingX: d.padding(tokens.spacing.medium)
        readonly property int paddingY: d.padding(tokens.spacing.medium)
        readonly property int compactPaddingY: d.padding(tokens.spacing.small)
        readonly property int minWidth: 100
        readonly property int compactMinWidth: 72
        readonly property int iconSize: tokens.size.iconMedium
        readonly property real radius: d.style("button", "", "radius", tokens.spacing.radiusXlarge)
        readonly property real borderWidth: d.style("button", "", "borderWidth", tokens.size.borderWidth)
        // The outline while hovered, pressed or focused.
        readonly property color borderActive: d.style("button", "", "borderActive", tokens.palette.overlayOrange)
        readonly property QtObject primary: QtObject {
            readonly property color background: d.style("button", "primary", "background", tokens.palette.primary)
            readonly property color backgroundHover: d.style("button", "primary", "backgroundHover", tokens.palette.primaryHover)
            readonly property color backgroundPressed: d.style("button", "primary", "backgroundPressed", tokens.palette.primaryPressed)
            readonly property color border: d.style("button", "primary", "border", background)
            readonly property color text: d.style("button", "primary", "text", tokens.palette.primaryForeground)
        }
        readonly property QtObject secondary: QtObject {
            readonly property color background: d.style("button", "secondary", "background", tokens.palette.backgroundSecondary)
            readonly property color backgroundHover: d.style("button", "secondary", "backgroundHover", tokens.palette.backgroundMuted)
            readonly property color backgroundPressed: d.style("button", "secondary", "backgroundPressed", tokens.palette.background)
            readonly property color border: d.style("button", "secondary", "border", tokens.palette.border)
            readonly property color text: d.style("button", "secondary", "text", tokens.palette.text)
        }
    }

    readonly property QtObject buttonRow: QtObject {
        readonly property int minButtonWidth: 140
    }

    // LogosFrame; LogosGroupBox, LogosTile and LogosStatCard are its variants.
    // A shadow shows where its colour isn't transparent.
    readonly property QtObject card: QtObject {
        readonly property real radius: d.style("card", "", "radius", tokens.spacing.radiusSmall)
        readonly property real borderWidth: d.style("card", "", "borderWidth", tokens.size.borderWidth)
        readonly property color background: d.style("card", "", "background", tokens.palette.surface)
        readonly property color border: d.style("card", "", "border", tokens.palette.border)
        readonly property color shadow: d.style("card", "", "shadow", "transparent")
        readonly property real shadowBlur: d.style("card", "", "shadowBlur", 16)
        // Downwards.
        readonly property real shadowOffset: d.style("card", "", "shadowOffset", 4)
        readonly property QtObject groupBox: QtObject {
            readonly property color background: d.style("card", "groupBox", "background", "transparent")
            readonly property color border: d.style("card", "groupBox", "border", tokens.palette.border)
            // The title.
            readonly property color text: d.style("card", "groupBox", "text", tokens.palette.textSecondary)
        }
        readonly property QtObject tile: QtObject {
            readonly property real radius: d.style("card", "tile", "radius", tokens.spacing.radiusMedium)
            readonly property color background: d.style("card", "tile", "background", tokens.palette.surface)
            readonly property color backgroundHover: d.style("card", "tile", "backgroundHover", tokens.palette.surfaceInteractiveHover)
            readonly property color backgroundPressed: d.style("card", "tile", "backgroundPressed", tokens.palette.surfaceRaised)
            readonly property color border: d.style("card", "tile", "border", tokens.palette.borderSubtle)
            readonly property color borderHover: d.style("card", "tile", "borderHover", tokens.palette.border)
            readonly property color borderPressed: d.style("card", "tile", "borderPressed", tokens.palette.borderStrong)
            // The monogram.
            readonly property color text: d.style("card", "tile", "text", tokens.palette.text)
            readonly property color shadow: d.style("card", "tile", "shadow", "transparent")
            readonly property real shadowBlur: d.style("card", "tile", "shadowBlur", 16)
            readonly property real shadowOffset: d.style("card", "tile", "shadowOffset", 4)
        }
        readonly property QtObject statCard: QtObject {
            readonly property real radius: d.style("card", "statCard", "radius", tokens.spacing.radiusLarge)
            readonly property color background: d.style("card", "statCard", "background", tokens.palette.surfaceRaised)
            readonly property color backgroundHover: d.style("card", "statCard", "backgroundHover", tokens.palette.surfaceInteractiveHover)
            readonly property color backgroundPressed: d.style("card", "statCard", "backgroundPressed", tokens.palette.surfaceRaised)
            // Drawn only where it isn't transparent.
            readonly property color border: d.style("card", "statCard", "border", "transparent")
            // The value.
            readonly property color text: d.style("card", "statCard", "text", tokens.palette.text)
            // The label.
            readonly property color textSecondary: d.style("card", "statCard", "textSecondary", tokens.palette.textSecondary)
            // The caption.
            readonly property color textTertiary: d.style("card", "statCard", "textTertiary", tokens.palette.textTertiary)
            readonly property color shadow: d.style("card", "statCard", "shadow", "transparent")
            readonly property real shadowBlur: d.style("card", "statCard", "shadowBlur", 16)
            readonly property real shadowOffset: d.style("card", "statCard", "shadowOffset", 4)
        }
    }

    readonly property QtObject checkbox: QtObject {
        readonly property int indicatorSize: tokens.size.controlXSmall
        readonly property real radius: d.style("checkbox", "", "radius", tokens.spacing.radiusSmall)
        readonly property real borderWidth: d.style("checkbox", "", "borderWidth", tokens.size.borderWidth)
        readonly property color background: d.style("checkbox", "", "background", tokens.palette.surface)
        readonly property color backgroundChecked: d.style("checkbox", "", "backgroundChecked", tokens.palette.primary)
        readonly property color border: d.style("checkbox", "", "border", tokens.palette.border)
        readonly property color borderFocus: d.style("checkbox", "", "borderFocus", tokens.palette.focus)
        // The check mark.
        readonly property color mark: d.style("checkbox", "", "mark", tokens.palette.primaryForeground)
        readonly property color text: d.style("checkbox", "", "text", tokens.palette.text)
    }

    readonly property QtObject combo: QtObject {
        readonly property int height: d.tappable(tokens.size.controlSmall)
        readonly property int paddingX: 10
        readonly property int indicatorSize: tokens.size.iconMedium
        readonly property int popupGap: 2
        readonly property real radius: d.style("combo", "", "radius", tokens.spacing.radiusSmall)
        readonly property real borderWidth: d.style("combo", "", "borderWidth", tokens.size.borderWidth)
        readonly property color background: d.style("combo", "", "background", tokens.palette.backgroundButton)
        readonly property color backgroundPressed: d.style("combo", "", "backgroundPressed", tokens.palette.pressed)
        readonly property color border: d.style("combo", "", "border", tokens.palette.border)
        readonly property color borderFocus: d.style("combo", "", "borderFocus", tokens.palette.overlayOrange)
        // The value, and the chevron.
        readonly property color text: d.style("combo", "", "text", tokens.palette.text)
        readonly property color placeholder: d.style("combo", "", "placeholder", tokens.palette.textTertiary)
    }

    readonly property QtObject copyButton: QtObject {
        readonly property int size: tokens.size.controlXSmall
        readonly property int iconSize: tokens.size.iconSmall
    }

    // LogosDialog, and LogosDrawer's fill and outline.
    readonly property QtObject dialog: QtObject {
        readonly property int handleWidth: 32
        readonly property int handleHeight: 4
        readonly property int sheetTopGap: tokens.size.touchTarget
        readonly property real radius: d.style("dialog", "", "radius", tokens.spacing.radiusLarge)
        // The top corners of a phone's bottom sheet.
        readonly property real sheetRadius: d.style("dialog", "", "sheetRadius", tokens.spacing.radiusXlarge)
        readonly property real borderWidth: d.style("dialog", "", "borderWidth", tokens.size.borderWidth)
        readonly property color background: d.style("dialog", "", "background", tokens.palette.backgroundSecondary)
        readonly property color border: d.style("dialog", "", "border", tokens.palette.border)
        // What covers the page behind it.
        readonly property color scrim: d.style("dialog", "", "scrim", tokens.palette.scrim)
        // A sheet's drag handle.
        readonly property color handle: d.style("dialog", "", "handle", tokens.palette.borderStrong)
        // The line under a full page's title.
        readonly property color separator: d.style("dialog", "", "separator", tokens.palette.borderSubtle)
        // The title.
        readonly property color text: d.style("dialog", "", "text", tokens.palette.text)
        // The message.
        readonly property color textSecondary: d.style("dialog", "", "textSecondary", tokens.palette.textSecondary)
    }

    readonly property QtObject dotMatrix: QtObject {
        readonly property int dotSize: 8
    }

    // LogosTextField; LogosTextArea and LogosSpinBox are its variants.
    readonly property QtObject field: QtObject {
        readonly property int width: 200
        readonly property int height: d.tappable(tokens.size.controlLarge)
        readonly property int paddingX: d.padding(tokens.spacing.medium)
        readonly property real radius: d.style("field", "", "radius", tokens.spacing.radiusSmall)
        readonly property real borderWidth: d.style("field", "", "borderWidth", tokens.size.borderWidth)
        readonly property color background: d.style("field", "", "background", tokens.palette.backgroundSecondary)
        readonly property color border: d.style("field", "", "border", tokens.palette.backgroundElevated)
        readonly property color borderFocus: d.style("field", "", "borderFocus", tokens.palette.overlayOrange)
        readonly property color text: d.style("field", "", "text", tokens.palette.text)
        readonly property color placeholder: d.style("field", "", "placeholder", tokens.palette.textTertiary)
        readonly property QtObject textArea: QtObject {
            readonly property color border: d.style("field", "textArea", "border", tokens.palette.border)
            readonly property color borderFocus: d.style("field", "textArea", "borderFocus", tokens.palette.primary)
        }
        readonly property QtObject spinBox: QtObject {
            readonly property color border: d.style("field", "spinBox", "border", tokens.palette.border)
            // The − and + buttons.
            readonly property color button: d.style("field", "spinBox", "button", tokens.palette.surface)
            readonly property color buttonPressed: d.style("field", "spinBox", "buttonPressed", tokens.palette.pressed)
            readonly property color buttonText: d.style("field", "spinBox", "buttonText", tokens.palette.text)
        }
    }

    readonly property QtObject icon: QtObject {
        readonly property int size: tokens.size.iconMedium
    }

    // LogosIconButton; flat ones, LogosPaginator's arrows and LogosInfoButton
    // are its variants.
    readonly property QtObject iconButton: QtObject {
        readonly property int size: d.tappable(tokens.size.controlLarge)
        readonly property int iconSize: tokens.size.iconMedium
        readonly property real radius: d.style("iconButton", "", "radius", tokens.spacing.radiusPill)
        readonly property real borderWidth: d.style("iconButton", "", "borderWidth", tokens.size.borderWidth)
        readonly property color background: d.style("iconButton", "", "background", tokens.palette.backgroundButton)
        readonly property color backgroundHover: d.style("iconButton", "", "backgroundHover", tokens.palette.backgroundMuted)
        readonly property color backgroundPressed: d.style("iconButton", "", "backgroundPressed", tokens.palette.background)
        readonly property color border: d.style("iconButton", "", "border", tokens.palette.borderStrong)
        // The outline while hovered, pressed or focused.
        readonly property color borderActive: d.style("iconButton", "", "borderActive", tokens.palette.overlayOrange)
        readonly property color icon: d.style("iconButton", "", "icon", tokens.palette.textTertiary)
        readonly property QtObject flat: QtObject {
            readonly property color icon: d.style("iconButton", "flat", "icon", tokens.palette.textTertiary)
            // LogosCopyButton's, while hovered, pressed or focused.
            readonly property color iconActive: d.style("iconButton", "flat", "iconActive", tokens.palette.text)
        }
        // The page cells, the page-size picker and the arrows' focus ring.
        readonly property QtObject paginator: QtObject {
            readonly property real radius: d.style("iconButton", "paginator", "radius", tokens.spacing.radiusLarge)
            readonly property real borderWidth: d.style("iconButton", "paginator", "borderWidth", tokens.size.borderWidth)
            readonly property color background: d.style("iconButton", "paginator", "background", tokens.palette.surfaceRecessed)
            readonly property color backgroundPressed: d.style("iconButton", "paginator", "backgroundPressed", tokens.palette.pressed)
            readonly property color backgroundCurrent: d.style("iconButton", "paginator", "backgroundCurrent", tokens.palette.surfaceContrast)
            readonly property color border: d.style("iconButton", "paginator", "border", tokens.palette.borderStrong)
            readonly property color borderActive: d.style("iconButton", "paginator", "borderActive", tokens.palette.overlayOrange)
            readonly property color text: d.style("iconButton", "paginator", "text", tokens.palette.textMuted)
            readonly property color textCurrent: d.style("iconButton", "paginator", "textCurrent", tokens.palette.backgroundBlack)
            readonly property color icon: d.style("iconButton", "paginator", "icon", tokens.palette.text)
        }
        // The ring and the "i"; active while hovered or open.
        readonly property QtObject info: QtObject {
            readonly property color border: d.style("iconButton", "info", "border", tokens.palette.borderGlyph)
            readonly property color borderActive: d.style("iconButton", "info", "borderActive", tokens.palette.text)
            readonly property color icon: d.style("iconButton", "info", "icon", tokens.palette.textMuted)
            readonly property color iconActive: d.style("iconButton", "info", "iconActive", tokens.palette.text)
        }
    }

    readonly property QtObject infoButton: QtObject {
        readonly property int size: tokens.size.iconSmall
        readonly property int fontSize: 9
        readonly property int dialogWidth: 560
    }

    // LogosItemDelegate and LogosListRow.
    readonly property QtObject listItem: QtObject {
        readonly property int height: d.tappable(tokens.size.controlMedium)
        readonly property int paddingX: d.padding(tokens.spacing.medium)
        readonly property real radius: d.style("listItem", "", "radius", 0)
        readonly property color background: d.style("listItem", "", "background", "transparent")
        // Also while focused.
        readonly property color backgroundHover: d.style("listItem", "", "backgroundHover", tokens.palette.hover)
        readonly property color backgroundPressed: d.style("listItem", "", "backgroundPressed", tokens.palette.pressed)
        readonly property color backgroundSelected: d.style("listItem", "", "backgroundSelected", d.alpha(tokens.palette.primary, 0.18))
        readonly property color text: d.style("listItem", "", "text", tokens.palette.text)
        // A row's subtitle, value, icon and chevron.
        readonly property color textSecondary: d.style("listItem", "", "textSecondary", tokens.palette.textSecondary)
        // A row's caption.
        readonly property color textTertiary: d.style("listItem", "", "textTertiary", tokens.palette.textTertiary)
        readonly property color separator: d.style("listItem", "", "separator", tokens.palette.borderSubtle)
    }

    readonly property QtObject listRow: QtObject {
        readonly property int height: d.tappable(52)
        readonly property int subtitleHeight: d.tappable(64)
        readonly property int paddingX: d.padding(tokens.spacing.large)
        readonly property int iconSize: tokens.size.iconMedium
    }

    // LogosMenu, its LogosMenuItems, and a LogosComboBox's list.
    readonly property QtObject menu: QtObject {
        readonly property int width: 200
        // The menu's and its items'.
        readonly property real radius: d.style("menu", "", "radius", tokens.spacing.radiusSmall)
        // The top corners of a phone's bottom sheet.
        readonly property real sheetRadius: d.style("menu", "", "sheetRadius", tokens.spacing.radiusXlarge)
        readonly property real borderWidth: d.style("menu", "", "borderWidth", tokens.size.borderWidth)
        readonly property color background: d.style("menu", "", "background", tokens.palette.backgroundSecondary)
        // A highlighted or focused item.
        readonly property color backgroundHover: d.style("menu", "", "backgroundHover", tokens.palette.surface)
        readonly property color border: d.style("menu", "", "border", tokens.palette.border)
        readonly property color borderFocus: d.style("menu", "", "borderFocus", tokens.palette.overlayOrange)
        // A sheet's drag handle.
        readonly property color handle: d.style("menu", "", "handle", tokens.palette.borderStrong)
        readonly property color text: d.style("menu", "", "text", tokens.palette.text)
    }

    readonly property QtObject menuItem: QtObject {
        readonly property int height: d.tappable(tokens.size.controlSmall)
        readonly property int paddingX: d.padding(tokens.spacing.medium)
    }

    // Logos.Layouts' navigation: LogosPageBar, LogosPageHeader, LogosSections
    // and LogosWizard's steps.
    readonly property QtObject navigation: QtObject {
        // A back button's, and a section's row on a desktop.
        readonly property real radius: d.style("navigation", "", "radius", tokens.spacing.radiusLarge)
        // A back button's.
        readonly property color backgroundPressed: d.style("navigation", "", "backgroundPressed", tokens.palette.pressed)
        readonly property QtObject pageBar: QtObject {
            readonly property color background: d.style("navigation", "pageBar", "background", tokens.palette.background)
            // The line under it, and while it's searching.
            readonly property color divider: d.style("navigation", "pageBar", "divider", tokens.palette.borderSubtle)
            readonly property color dividerActive: d.style("navigation", "pageBar", "dividerActive", tokens.palette.primary)
            // The back arrow, and the bar's 🔍, ✕ and ⋯.
            readonly property color icon: d.style("navigation", "pageBar", "icon", tokens.palette.textTertiary)
            // The title.
            readonly property color text: d.style("navigation", "pageBar", "text", tokens.palette.text)
            // A phone's open search: its magnifier and its placeholder.
            readonly property color searchIcon: d.style("navigation", "pageBar", "searchIcon", tokens.palette.textSecondary)
            readonly property color placeholder: d.style("navigation", "pageBar", "placeholder", tokens.palette.textTertiary)
        }
        readonly property QtObject sections: QtObject {
            // A desktop's list of sections.
            readonly property color backgroundSelected: d.style("navigation", "sections", "backgroundSelected", tokens.palette.backgroundButton)
            readonly property color text: d.style("navigation", "sections", "text", tokens.palette.textTertiary)
            readonly property color textSelected: d.style("navigation", "sections", "textSelected", tokens.palette.text)
            // A hovered one's, on the page.
            readonly property color textHover: d.style("navigation", "sections", "textHover", tokens.palette.text)
            // The cards holding a phone's list and a section.
            readonly property color card: d.style("navigation", "sections", "card", tokens.palette.surfaceRaised)
            readonly property real cardRadius: d.style("navigation", "sections", "cardRadius", tokens.spacing.radiusXlarge)
        }
        readonly property QtObject wizard: QtObject {
            // A step's bar ahead of the current one; up to it, stepDone.
            readonly property color step: d.style("navigation", "wizard", "step", tokens.palette.border)
            readonly property color stepDone: d.style("navigation", "wizard", "stepDone", tokens.palette.primary)
            readonly property color text: d.style("navigation", "wizard", "text", tokens.palette.textTertiary)
            readonly property color textCurrent: d.style("navigation", "wizard", "textCurrent", tokens.palette.text)
        }
    }

    readonly property QtObject notice: QtObject {
        readonly property int iconPlateSize: 28
        readonly property int iconSize: tokens.size.iconSmall
        readonly property int closeButtonSize: tokens.size.iconMedium
        readonly property int closeIconSize: tokens.size.iconXSmall
    }

    readonly property QtObject paginator: QtObject {
        readonly property int height: buttonSize
        readonly property int buttonSize: tokens.touch ? d.tappable(tokens.size.controlMedium)
                                                       : tokens.size.controlMedium
        readonly property int buttonMinWidth: tokens.touch ? buttonSize : tokens.size.controlXSmall
        readonly property int pageSizeMinWidth: 80
        readonly property int pageSizeWidth: 130
    }

    readonly property QtObject progressBar: QtObject {
        readonly property int width: 200
        readonly property int height: 8
        // At most half the height: 999 makes a pill.
        readonly property real radius: d.style("progressBar", "", "radius", 999)
        readonly property color track: d.style("progressBar", "", "track", tokens.palette.backgroundSecondary)
        readonly property color fill: d.style("progressBar", "", "fill", tokens.palette.primary)
    }

    readonly property QtObject qrCode: QtObject {
        readonly property int size: 200
    }

    readonly property QtObject radio: QtObject {
        readonly property int indicatorSize: 22
        readonly property int dotSize: 8
        readonly property real borderWidth: d.style("radio", "", "borderWidth", tokens.size.borderWidth)
        readonly property color background: d.style("radio", "", "background", tokens.palette.surface)
        readonly property color border: d.style("radio", "", "border", tokens.palette.border)
        readonly property color borderFocus: d.style("radio", "", "borderFocus", tokens.palette.focus)
        // The dot, and the outline while checked.
        readonly property color mark: d.style("radio", "", "mark", tokens.palette.primary)
        readonly property color text: d.style("radio", "", "text", tokens.palette.text)
    }

    readonly property QtObject scrollBar: QtObject {
        readonly property int thickness: 6
    }

    readonly property QtObject search: QtObject {
        readonly property int width: 400
        // A page's search narrower than this folds into its icon: room for
        // the icon, a word and the shortcut hint.
        readonly property int minimumWidth: 200
        readonly property int height: d.tappable(54)
        readonly property int paddingLeft: 10
        readonly property int iconSize: tokens.size.iconMedium
        readonly property int clearButtonSize: tokens.size.iconMedium
        readonly property int clearIconSize: 14
        readonly property int hintHeight: 20
        readonly property real radius: d.style("search", "", "radius", tokens.spacing.radiusLarge)
        readonly property real borderWidth: d.style("search", "", "borderWidth", tokens.size.borderWidth)
        readonly property color background: d.style("search", "", "background", tokens.palette.background)
        readonly property color border: d.style("search", "", "border", tokens.palette.borderSubtle)
        readonly property color borderFocus: d.style("search", "", "borderFocus", tokens.palette.primary)
        // The magnifier and the clear button.
        readonly property color icon: d.style("search", "", "icon", tokens.palette.textSecondary)
        readonly property color text: d.style("search", "", "text", tokens.palette.text)
        readonly property color placeholder: d.style("search", "", "placeholder", tokens.palette.textTertiary)
        // A flat one (`flat`) has no fill: its text and icons are on what's under it.
        readonly property QtObject flat: QtObject {
            readonly property color icon: d.style("search", "flat", "icon", tokens.palette.textSecondary)
            readonly property color text: d.style("search", "flat", "text", tokens.palette.text)
            readonly property color placeholder: d.style("search", "flat", "placeholder", tokens.palette.textTertiary)
        }
    }

    readonly property QtObject searchToggle: QtObject {
        readonly property int fieldWidth: 280
    }

    readonly property QtObject segmented: QtObject {
        readonly property int height: d.tappable(tokens.size.controlLarge)
        // Between the container's edge and the chosen segment's pill.
        readonly property int inset: tokens.spacing.tiny
        readonly property int paddingX: d.padding(tokens.spacing.medium)
        // The container's and the pill's.
        readonly property real radius: d.style("segmented", "", "radius", tokens.spacing.radiusPill)
        readonly property real borderWidth: d.style("segmented", "", "borderWidth", tokens.size.borderWidth)
        readonly property color background: d.style("segmented", "", "background", tokens.palette.surfaceRecessed)
        readonly property color backgroundChecked: d.style("segmented", "", "backgroundChecked", tokens.palette.surface)
        readonly property color border: d.style("segmented", "", "border", tokens.palette.border)
        readonly property color borderFocus: d.style("segmented", "", "borderFocus", tokens.palette.focus)
        readonly property color text: d.style("segmented", "", "text", tokens.palette.textSubtle)
        // The chosen segment's label.
        readonly property color textChecked: d.style("segmented", "", "textChecked", tokens.palette.text)
        // A hovered one's, on the background.
        readonly property color textHover: d.style("segmented", "", "textHover", tokens.palette.text)
    }

    readonly property QtObject slider: QtObject {
        readonly property int width: 200
        readonly property int trackHeight: 4
        readonly property int handleSize: 18
        // The track's and its fill's.
        readonly property real radius: d.style("slider", "", "radius", tokens.spacing.radiusTiny)
        readonly property color track: d.style("slider", "", "track", tokens.palette.backgroundSecondary)
        readonly property color fill: d.style("slider", "", "fill", tokens.palette.primary)
        readonly property color handle: d.style("slider", "", "handle", fill)
        readonly property color handlePressed: d.style("slider", "", "handlePressed", tokens.palette.primaryPressed)
        readonly property color handleBorder: d.style("slider", "", "handleBorder", tokens.palette.border)
        readonly property color borderFocus: d.style("slider", "", "borderFocus", tokens.palette.overlayOrange)
    }

    readonly property QtObject spinBox: QtObject {
        readonly property int height: tokens.touch ? Math.max(tokens.field.height, tokens.size.touchTarget)
                                                   : tokens.size.controlSmall
        readonly property int buttonWidth: tokens.touch ? tokens.size.touchTarget : 28
    }

    readonly property QtObject spinner: QtObject {
        readonly property int size: tokens.size.controlMedium
        readonly property int thickness: 3
        readonly property int dotSize: 6
        readonly property int dotInset: 2
    }

    readonly property QtObject stageLane: QtObject {
        readonly property int width: 200
        readonly property int height: 30
        readonly property int notch: 14
        readonly property int gap: 2
        readonly property int cornerRadius: 3
    }

    readonly property QtObject stateView: QtObject {
        readonly property int maxWidth: 400
        readonly property int iconSize: 40
    }

    readonly property QtObject statCard: QtObject {
        readonly property int minHeight: 108
        readonly property int iconSize: tokens.size.iconSmall
    }

    // LogosTabButton and LogosTabBar.
    readonly property QtObject tab: QtObject {
        readonly property int height: d.tappable(tokens.size.controlLarge)
        readonly property int paddingX: d.padding(tokens.spacing.small)
        readonly property int spacing: 6
        readonly property int iconSize: tokens.size.iconMedium
        readonly property int underlineHeight: 2
        // A tab's label and icon.
        readonly property color text: d.style("tab", "", "text", tokens.palette.textTertiary)
        readonly property color textChecked: d.style("tab", "", "textChecked", tokens.palette.primary)
        // The bar's line under the current tab.
        readonly property color indicator: d.style("tab", "", "indicator", textChecked)
        // The bar's line under every tab.
        readonly property color track: d.style("tab", "", "track", tokens.palette.borderHairline)
        // A focused tab's underline.
        readonly property color borderFocus: d.style("tab", "", "borderFocus", tokens.palette.overlayOrange)
    }

    readonly property QtObject tabBar: QtObject {
        readonly property int indicatorHeight: 3
    }

    readonly property QtObject table: QtObject {
        readonly property int rowHeight: 64
        readonly property int headerHeight: tokens.touch ? d.tappable(tokens.size.controlMedium)
                                                         : tokens.size.controlMedium
        readonly property int columnMinWidth: 80
        readonly property int selectionColumnWidth: tokens.touch ? tokens.size.touchTarget
                                                                 : tokens.size.controlLarge
        readonly property int sortIconWidth: tokens.size.iconXSmall
        readonly property int sortIconHeight: 8
        // The header's cells, over the header's backgroundButton.
        readonly property color headerBackground: d.style("table", "", "headerBackground", d.alpha(tokens.palette.backgroundInset, 0.6))
        readonly property color headerText: d.style("table", "", "headerText", tokens.palette.textSecondary)
        readonly property color text: d.style("table", "", "text", tokens.palette.text)
        // The line between rows.
        readonly property color grid: d.style("table", "", "grid", tokens.palette.borderTertiaryMuted)
        // A row, under touch.
        readonly property color backgroundPressed: d.style("table", "", "backgroundPressed", tokens.palette.pressed)
        readonly property color backgroundSelected: d.style("table", "", "backgroundSelected", d.alpha(tokens.palette.primary, 0.18))
    }

    readonly property QtObject tile: QtObject {
        readonly property int size: tokens.touch ? d.tappable(tokens.size.controlLarge)
                                                 : tokens.size.controlLarge
    }

    // LogosSwitch (`switch` is reserved in JavaScript); a theme's `switch`.
    readonly property QtObject toggle: QtObject {
        readonly property int width: 40
        readonly property int height: tokens.size.controlXSmall
        readonly property int trackWidth: 36
        readonly property int trackHeight: 20
        // The track's, handle's and focus ring's, at most half their height.
        readonly property real radius: d.style("switch", "", "radius", 999)
        readonly property real borderWidth: d.style("switch", "", "borderWidth", tokens.size.borderWidth)
        readonly property color track: d.style("switch", "", "track", tokens.palette.surface)
        readonly property color trackChecked: d.style("switch", "", "trackChecked", tokens.palette.primary)
        readonly property color border: d.style("switch", "", "border", tokens.palette.border)
        readonly property color borderFocus: d.style("switch", "", "borderFocus", tokens.palette.focus)
        readonly property color handle: d.style("switch", "", "handle", tokens.palette.text)
        readonly property color handleChecked: d.style("switch", "", "handleChecked", tokens.palette.primaryForeground)
        readonly property color text: d.style("switch", "", "text", tokens.palette.text)
    }

    readonly property QtObject toolButton: QtObject {
        readonly property int size: d.tappable(tokens.size.controlMedium)
        readonly property real radius: d.style("toolButton", "", "radius", tokens.spacing.radiusSmall)
        readonly property color background: d.style("toolButton", "", "background", "transparent")
        readonly property color backgroundHover: d.style("toolButton", "", "backgroundHover", tokens.palette.surface)
        readonly property color backgroundPressed: d.style("toolButton", "", "backgroundPressed", tokens.palette.pressed)
        readonly property color borderFocus: d.style("toolButton", "", "borderFocus", tokens.palette.overlayOrange)
        readonly property color text: d.style("toolButton", "", "text", tokens.palette.text)
    }

    readonly property QtObject toolSeparator: QtObject {
        readonly property int length: tokens.size.controlXSmall
    }

    readonly property QtObject toolTip: QtObject {
        readonly property int height: 20
        readonly property int paddingX: 6
        readonly property int paddingY: 2
        readonly property real radius: d.style("toolTip", "", "radius", tokens.spacing.radiusSmall)
        // The bubble and its tail.
        readonly property color background: d.style("toolTip", "", "background", tokens.palette.backgroundSecondary)
        readonly property color text: d.style("toolTip", "", "text", d.alpha(tokens.palette.text, 0.6))
    }

    readonly property QtObject warningDialog: QtObject {
        readonly property int iconSize: 18
    }
}
