pragma Singleton
import QtQuick

import Logos.Theme

// A theme's icon pack replaces any of these but the download sources, by name
// (docs/themes.md, "Icons"); the rest stay the design system's own.
QtObject {
    readonly property var _pack: Theme.icons

    // Arrows
    readonly property url back:             _pack.back ?? Qt.resolvedUrl("icons/back.svg")
    readonly property url arrowLeft:        _pack.arrowLeft ?? Qt.resolvedUrl("icons/arrow-left-s-line.svg")
    readonly property url arrowLeftDouble:  _pack.arrowLeftDouble ?? Qt.resolvedUrl("icons/arrow-left-double-line.svg")
    readonly property url arrowRight:       _pack.arrowRight ?? Qt.resolvedUrl("icons/arrow-right-s-line.svg")
    readonly property url arrowRightDouble: _pack.arrowRightDouble ?? Qt.resolvedUrl("icons/arrow-right-double-line.svg")
    readonly property url triangleUp:       _pack.triangleUp ?? Qt.resolvedUrl("icons/triangle_up.svg")
    readonly property url triangleDown:     _pack.triangleDown ?? Qt.resolvedUrl("icons/triangle_down.svg")

    // Actions
    readonly property url refresh:  _pack.refresh ?? Qt.resolvedUrl("icons/refresh.svg")
    readonly property url install:  _pack.install ?? Qt.resolvedUrl("icons/install.svg")
    readonly property url trash:    _pack.trash ?? Qt.resolvedUrl("icons/delete.svg")
    readonly property url more:     _pack.more ?? Qt.resolvedUrl("icons/more.svg")
    readonly property url search:   _pack.search ?? Qt.resolvedUrl("icons/search.svg")
    readonly property url filter:   _pack.filter ?? Qt.resolvedUrl("icons/filter.svg")
    readonly property url close:    _pack.close ?? Qt.resolvedUrl("icons/close.svg")
    readonly property url copy:     _pack.copy ?? Qt.resolvedUrl("icons/copy.svg")
    readonly property url check:    _pack.check ?? Qt.resolvedUrl("icons/check.svg")

    // View modes
    readonly property url grid:     _pack.grid ?? Qt.resolvedUrl("icons/grid.svg")
    readonly property url list:     _pack.list ?? Qt.resolvedUrl("icons/list.svg")
    readonly property url pages:    _pack.pages ?? Qt.resolvedUrl("icons/pages.svg")

    // Status
    readonly property url warning:  _pack.warning ?? Qt.resolvedUrl("icons/warning.svg")
    readonly property url info:     _pack.info ?? Qt.resolvedUrl("icons/info.svg")

    // Navigation: a host's sections, and the tile behind an app's icon
    readonly property url dashboard: _pack.dashboard ?? Qt.resolvedUrl("icons/dashboard.svg")
    readonly property url modules:   _pack.modules ?? Qt.resolvedUrl("icons/modules.svg")
    readonly property url settings:  _pack.settings ?? Qt.resolvedUrl("icons/settings.svg")
    readonly property url workspace: _pack.workspace ?? Qt.resolvedUrl("icons/workspace.svg")

    // Download sources: never replaced, so a pack can't make one look like another
    readonly property url logosStorage: Qt.resolvedUrl("icons/logos-storage.svg")
    readonly property url github:       Qt.resolvedUrl("icons/github.svg")
    readonly property url localFile:    Qt.resolvedUrl("icons/install.svg")

    // Artwork
    //
    // Shipped PLAIN — the photograph as delivered, no grading, no tint. How
    // dark it wants to be depends on what is laid over it, which is the
    // consuming app's decision: blockchain-ui tints it for its setup screen,
    // and a future consumer may want it untouched. Baking a tint in here would
    // have made one app's choice everybody's.
    readonly property url onboardingBackdrop: Qt.resolvedUrl("icons/onboarding-tents.jpg")
}
