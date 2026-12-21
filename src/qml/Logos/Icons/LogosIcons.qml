pragma Singleton
import QtQuick

import Logos.Theme

// The design system's icons. A theme's icon pack replaces any of these but
// the brand marks, by name (docs/themes.md, "Icons"). `unthemed` has the
// design system's own, for an icon whose meaning a theme mustn't change.
QtObject {
    component Files: QtObject {
        // Arrows
        readonly property url back:             Qt.resolvedUrl("icons/back.svg")
        readonly property url arrowLeft:        Qt.resolvedUrl("icons/arrow-left-s-line.svg")
        readonly property url arrowLeftDouble:  Qt.resolvedUrl("icons/arrow-left-double-line.svg")
        readonly property url arrowRight:       Qt.resolvedUrl("icons/arrow-right-s-line.svg")
        readonly property url arrowRightDouble: Qt.resolvedUrl("icons/arrow-right-double-line.svg")
        readonly property url triangleUp:       Qt.resolvedUrl("icons/triangle_up.svg")
        readonly property url triangleDown:     Qt.resolvedUrl("icons/triangle_down.svg")

        // Actions
        readonly property url refresh:          Qt.resolvedUrl("icons/refresh.svg")
        readonly property url install:          Qt.resolvedUrl("icons/install.svg")
        readonly property url trash:            Qt.resolvedUrl("icons/delete.svg")
        readonly property url more:             Qt.resolvedUrl("icons/more.svg")
        readonly property url search:           Qt.resolvedUrl("icons/search.svg")
        readonly property url filter:           Qt.resolvedUrl("icons/filter.svg")
        readonly property url close:            Qt.resolvedUrl("icons/close.svg")
        readonly property url copy:             Qt.resolvedUrl("icons/copy.svg")
        readonly property url check:            Qt.resolvedUrl("icons/check.svg")

        // View modes
        readonly property url grid:             Qt.resolvedUrl("icons/grid.svg")
        readonly property url list:             Qt.resolvedUrl("icons/list.svg")
        readonly property url pages:            Qt.resolvedUrl("icons/pages.svg")

        // Status
        readonly property url warning:          Qt.resolvedUrl("icons/warning.svg")
        readonly property url info:             Qt.resolvedUrl("icons/info.svg")

        // Navigation: a host's sections, and the tile behind an app's icon
        readonly property url dashboard:        Qt.resolvedUrl("icons/dashboard.svg")
        readonly property url modules:          Qt.resolvedUrl("icons/modules.svg")
        readonly property url settings:         Qt.resolvedUrl("icons/settings.svg")
        readonly property url workspace:        Qt.resolvedUrl("icons/workspace.svg")
    }

    readonly property Files unthemed: Files {}
    readonly property var _pack: Theme.icons

    // Arrows
    readonly property url back:             _pack.back ?? unthemed.back
    readonly property url arrowLeft:        _pack.arrowLeft ?? unthemed.arrowLeft
    readonly property url arrowLeftDouble:  _pack.arrowLeftDouble ?? unthemed.arrowLeftDouble
    readonly property url arrowRight:       _pack.arrowRight ?? unthemed.arrowRight
    readonly property url arrowRightDouble: _pack.arrowRightDouble ?? unthemed.arrowRightDouble
    readonly property url triangleUp:       _pack.triangleUp ?? unthemed.triangleUp
    readonly property url triangleDown:     _pack.triangleDown ?? unthemed.triangleDown

    // Actions
    readonly property url refresh:          _pack.refresh ?? unthemed.refresh
    readonly property url install:          _pack.install ?? unthemed.install
    readonly property url trash:            _pack.trash ?? unthemed.trash
    readonly property url more:             _pack.more ?? unthemed.more
    readonly property url search:           _pack.search ?? unthemed.search
    readonly property url filter:           _pack.filter ?? unthemed.filter
    readonly property url close:            _pack.close ?? unthemed.close
    readonly property url copy:             _pack.copy ?? unthemed.copy
    readonly property url check:            _pack.check ?? unthemed.check

    // View modes
    readonly property url grid:             _pack.grid ?? unthemed.grid
    readonly property url list:             _pack.list ?? unthemed.list
    readonly property url pages:            _pack.pages ?? unthemed.pages

    // Status
    readonly property url warning:          _pack.warning ?? unthemed.warning
    readonly property url info:             _pack.info ?? unthemed.info

    // Navigation: a host's sections, and the tile behind an app's icon
    readonly property url dashboard:        _pack.dashboard ?? unthemed.dashboard
    readonly property url modules:          _pack.modules ?? unthemed.modules
    readonly property url settings:         _pack.settings ?? unthemed.settings
    readonly property url workspace:        _pack.workspace ?? unthemed.workspace

    // Download sources: brand marks, never replaced
    readonly property url logosStorage: Qt.resolvedUrl("icons/logos-storage.svg")
    readonly property url github:       Qt.resolvedUrl("icons/github.svg")

    // Artwork
    //
    // Shipped PLAIN — the photograph as delivered, no grading, no tint. How
    // dark it wants to be depends on what is laid over it, which is the
    // consuming app's decision: blockchain-ui tints it for its setup screen,
    // and a future consumer may want it untouched. Baking a tint in here would
    // have made one app's choice everybody's.
    readonly property url onboardingBackdrop: Qt.resolvedUrl("icons/onboarding-tents.jpg")
}
