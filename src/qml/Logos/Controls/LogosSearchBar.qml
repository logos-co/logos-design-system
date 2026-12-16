import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls
import Logos.Icons

// Public API:
//     text             alias — read/write the current query
//     placeholderText  alias — default "Search..."
//     echoMode         alias
//     iconSource       URL of the leading icon (empty hides it; defaults to
//                      the bundled icons/search.svg)
//     shortcutHint     literal text to render in the trailing chip
//                      (e.g. "⌘ K", "Ctrl+K"). Display-only — does not
//                      bind anything. For platform-aware text, pass the
//                      `nativeText` of the consumer's own Shortcut. Shown
//                      only where a keyboard is (Theme.hasKeyboard), at any
//                      width.
//     clearable        show a ✕ while the field has text (default true).
//                      A search that filters a list is view state and should
//                      survive navigation, which only works if there is an
//                      obvious way out of it. Turn off for fields that are
//                      cleared some other way, or that must not be.
//     flat             no border or fill of its own, for a search that is a
//                      whole bar (LogosSearchToggle on a phone). Default false.
//     textColor, placeholderTextColor, iconColor
//                      the query, the placeholder, the magnifier and ✕
//                      (default: Theme.controls.search, or search.flat when
//                      flat)
//
// Read-only inspection aliases:
//     textInput        the inner TextInput (cursor, selection, etc.)
//     fieldItem        the inner LogosTextField
//     iconItem         the leading icon container
//     clearItem        the trailing clear button
//     shortcutItem     the trailing shortcut chip
//
// Signal:
//     submitted(text)  emitted when the user presses Return/Enter
//
// Example (with consumer-owned shortcut and platform-aware chip text):
//     Shortcut {
//         id: searchShortcut
//         sequence: "Ctrl+K"
//         context: Qt.WindowShortcut
//         onActivated: {
//             searchBar.textInput.forceActiveFocus()
//             searchBar.textInput.selectAll()
//         }
//     }
//     LogosSearchBar {
//         id: searchBar
//         shortcutHint: searchShortcut.nativeText   // "⌘ K" on macOS
//         placeholderText: qsTr("Search packages...")
//         onSubmitted: function(text) { runSearch(text) }
//     }
Control {
    id: root

    property alias text: field.text
    property alias placeholderText: field.placeholderText
    property alias echoMode: field.echoMode
    property url iconSource: LogosIcons.search
    property string shortcutHint: ""
    property bool clearable: true
    property bool flat: false
    property color textColor: flat ? Theme.controls.search.flat.text : Theme.controls.search.text
    property color placeholderTextColor: flat ? Theme.controls.search.flat.placeholder
                                              : Theme.controls.search.placeholder
    property color iconColor: flat ? Theme.controls.search.flat.icon : Theme.controls.search.icon

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias textInput: field.textInput
    readonly property alias fieldItem: field
    readonly property alias iconItem: iconHolder
    readonly property alias clearItem: clearButton
    readonly property alias shortcutItem: shortcutChip

    QtObject {
        id: d

        readonly property bool clearVisible:
            root.clearable && field.text.length > 0
    }

    signal submitted(string text)

    implicitWidth: Theme.controls.search.width
    implicitHeight: Theme.controls.search.height

    // Match the figma spec (8/8/8/10).
    leftPadding: Theme.controls.search.paddingLeft
    rightPadding: Theme.spacing.small
    topPadding: Theme.spacing.small
    bottomPadding: Theme.spacing.small

    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: true
    onActiveFocusChanged: if (activeFocus)
        field.textInput.forceActiveFocus()

    background: Rectangle {
        visible: !root.flat
        color: Theme.controls.search.background
        radius: Theme.controls.search.radius
        // A theme without outlines still shows focus.
        border.width: field.textInput.activeFocus
                      ? Math.max(Theme.controls.search.borderWidth, Theme.size.borderWidth)
                      : Theme.controls.search.borderWidth
        border.color: field.textInput.activeFocus
                      ? Theme.controls.search.borderFocus
                      : Theme.controls.search.border
    }

    contentItem: RowLayout {
        spacing: Theme.spacing.small

        Item {
            id: iconHolder

            Layout.alignment: Qt.AlignVCenter
            visible: root.iconSource.toString().length > 0
            implicitWidth: Theme.controls.search.iconSize
            implicitHeight: Theme.controls.search.iconSize

            Image {
                id: iconImg
                anchors.fill: parent
                source: root.iconSource
                sourceSize: Qt.size(parent.width * 2, parent.height * 2)
                fillMode: Image.PreserveAspectFit
                visible: false
            }
            MultiEffect {
                anchors.fill: iconImg
                source: iconImg
                colorization: 1.0
                colorizationColor: root.iconColor
            }
        }

        LogosTextField {
            id: field

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignVCenter
            background: Item {}
            textColor: root.textColor
            placeholderTextColor: root.placeholderTextColor
            placeholderText: "Search..."
            activeFocusOnTab: false
            textInput.activeFocusOnTab: false
        }

        LogosIconButton {
            id: clearButton

            Layout.alignment: Qt.AlignVCenter
            visible: d.clearVisible
            flat: true
            size: Theme.controls.search.clearButtonSize
            iconSize: Theme.controls.search.clearIconSize
            iconSource: LogosIcons.close
            iconColor: root.iconColor
            focusPolicy: Qt.NoFocus
            activeFocusOnTab: false
            Accessible.name: qsTr("Clear search")
            onClicked: {
                field.text = ""
                field.textInput.forceActiveFocus()
            }
        }

        Rectangle {
            id: shortcutChip

            Layout.alignment: Qt.AlignVCenter
            visible: root.shortcutHint.length > 0 && Theme.hasKeyboard
            implicitWidth: shortcutLabel.implicitWidth + Theme.spacing.medium
            implicitHeight: Theme.controls.search.hintHeight

            color: Theme.palette.surfaceRaised
            radius: Theme.spacing.radiusSmall
            border.width: Theme.size.borderWidth
            border.color: Theme.palette.borderSubtle

            LogosText {
                id: shortcutLabel

                anchors.centerIn: parent
                text: root.shortcutHint
                font.pixelSize: Theme.typography.secondaryText
                font.weight: Theme.typography.weightMedium
                color: Theme.palette.textSecondary
            }
        }
    }

    // Forward the inner TextInput's `accepted` signal 
    Connections {
        target: field.textInput
        function onAccepted() { root.submitted(field.text) }
    }
}
