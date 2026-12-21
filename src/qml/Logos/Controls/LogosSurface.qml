import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

import Logos.Theme

// LogosSurface — an Item drawn like a Rectangle (color, radius, border; none
// of Rectangle's other properties) that a theme may paint with a gradient:
// the theme's gradient for `slot` where it has one, else `color`. The
// built-in themes have none, so under them it draws as a Rectangle would.
//
// Slots (docs/themes.md):
//     "background"  the page. The gradient spans the window, so every surface
//                   painting it lines up. Put one under a view's page; parts
//                   in the page's colour over it, such as a page bar, set
//                   followsPage and continue it.
//     "primary"     a high-emphasis fill: a primary button, a switch that is
//                   on, the filled part of a slider or progress bar. The
//                   gradient spans the item.
//
// Public API:
//     slot          "", "background" or "primary"; "" always draws `color`
//     color         the fill without a gradient (default transparent). A
//                   translucent stop shows the slot's palette colour, never
//                   this: Theme.gradients has the stops as drawn
//     radius        corner radius, as a Rectangle's
//     border.width, border.color   as a Rectangle's
//     followsPage   for a part in the page's colour on top of the page: it
//                   shows the background gradient only while a surface
//                   without followsPage paints the page in this QML engine
//                   (one per view in Basecamp), so a page that keeps its
//                   solid colour keeps solid bars
//     stateLayer    a colour (with alpha) laid over the gradient or the
//                   picture for hover or press; a solid fill changes `color`
//                   instead
//     picture       an image URL drawn over the fill or gradient, inside the
//                   border and corners, covering the area the slot's gradient
//                   spans (the window for "background", else the item),
//                   cropped, never stretched; "" for none. Read at the
//                   screen's pixels, never cached. Rounded corners need a
//                   GPU: under Qt Quick's software renderer a rounded
//                   surface shows no picture. A host sets it to its
//                   theme's picture (ThemeManager::picture, which only the
//                   host's engines can load). An app may set its own image;
//                   keeping text over it readable is the app's job, as only
//                   a theme's picture is checked
//     hasGradient   read-only; the gradient is drawn instead of `color`
//
// Example:
//     LogosSurface {
//         anchors.fill: parent
//         slot: "background"
//         color: Theme.palette.background
//     }
Item {
    id: root

    property string slot: ""
    property color color: "transparent"
    property real radius: 0
    // A named type, so `border.width: 1` can be set as on a Rectangle.
    component Border: QtObject {
        property real width: 0
        property color color: "black"
    }
    readonly property Border border: Border {}
    property bool followsPage: false
    property color stateLayer: "transparent"
    property url picture: ""
    // Internal: rounded corners are a MultiEffect mask, which Qt Quick's
    // software renderer doesn't draw. Tests set it to check the mask.
    property bool _masks: GraphicsInfo.api !== GraphicsInfo.Software

    readonly property bool hasGradient: d.spec !== null
                                        && (!followsPage || Theme._backgroundPages > 0)

    // Exposed for inspection (e.g., from tests). Read-only.
    readonly property alias fillItem: fill
    readonly property alias gradientItem: gradientLoader
    readonly property Item pictureItem: pictureLoader.item ? pictureLoader.item.image : null

    Rectangle {
        id: fill
        anchors.fill: parent
        visible: !root.hasGradient
        color: root.color
        radius: root.radius
        border.width: root.border.width
        border.color: root.border.color

        // Over a picture not shown (loading, refused, or rounded without a
        // mask), inside the border; a solid fill alone changes `color`.
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.border.width
            visible: root.stateLayer.a > 0 && d.hasPicture && !d.pictureShown
            color: root.stateLayer
            radius: d.innerRadius
        }
    }

    Loader {
        id: gradientLoader
        anchors.fill: parent
        active: root.hasGradient
        sourceComponent: Shape {
            id: shape

            // While a theme switch takes the gradient away, until unloaded.
            readonly property var spec: d.spec ? d.spec : d.noGradient
            readonly property bool radial: spec.type === "radial"
            readonly property rect area: d.area
            // 0° runs left to right, 90° top to bottom (not CSS's angles),
            // through the centre and far enough to reach the corners.
            readonly property real angle: radial ? 0 : spec.angle * Math.PI / 180
            readonly property real half: (Math.abs(area.width * Math.cos(angle))
                                          + Math.abs(area.height * Math.sin(angle))) / 2

            function stop(i) {
                const stops = spec.stops
                return stops[Math.min(i, stops.length - 1)]
            }

            // Square corners get hard edges, as a Rectangle's. The curve
            // renderer antialiases every edge, and what is under the surface
            // showed through along each: a line round a page.
            preferredRendererType: path.r > 0 ? Shape.CurveRenderer : Shape.GeometryRenderer

            ShapePath {
                id: path
                // A stroke is centred on its path; this keeps it inside.
                readonly property real inset: root.border.width / 2
                readonly property real r: Math.max(0, Math.min(root.radius, root.width / 2, root.height / 2) - inset)
                readonly property real left: inset
                readonly property real top: inset
                readonly property real right: root.width - inset
                readonly property real bottom: root.height - inset

                strokeWidth: root.border.width > 0 ? root.border.width : -1
                strokeColor: root.border.width > 0 ? root.border.color : "transparent"
                // Fills square corners; the default bevel cuts them off.
                joinStyle: ShapePath.MiterJoin
                fillGradient: shape.radial ? radialGradient : linearGradient

                startX: left + r
                startY: top
                PathLine { x: path.right - path.r; y: path.top }
                PathArc { x: path.right; y: path.top + path.r; radiusX: path.r; radiusY: path.r }
                PathLine { x: path.right; y: path.bottom - path.r }
                PathArc { x: path.right - path.r; y: path.bottom; radiusX: path.r; radiusY: path.r }
                PathLine { x: path.left + path.r; y: path.bottom }
                PathArc { x: path.left; y: path.bottom - path.r; radiusX: path.r; radiusY: path.r }
                PathLine { x: path.left; y: path.top + path.r }
                PathArc { x: path.left + path.r; y: path.top; radiusX: path.r; radiusY: path.r }
            }

            // A theme has 2 to 8 stops; the spare ones repeat the last.
            LinearGradient {
                id: linearGradient
                x1: shape.area.x + shape.area.width / 2 - Math.cos(shape.angle) * shape.half
                y1: shape.area.y + shape.area.height / 2 - Math.sin(shape.angle) * shape.half
                x2: shape.area.x + shape.area.width / 2 + Math.cos(shape.angle) * shape.half
                y2: shape.area.y + shape.area.height / 2 + Math.sin(shape.angle) * shape.half
                GradientStop { position: shape.stop(0).position; color: shape.stop(0).color }
                GradientStop { position: shape.stop(1).position; color: shape.stop(1).color }
                GradientStop { position: shape.stop(2).position; color: shape.stop(2).color }
                GradientStop { position: shape.stop(3).position; color: shape.stop(3).color }
                GradientStop { position: shape.stop(4).position; color: shape.stop(4).color }
                GradientStop { position: shape.stop(5).position; color: shape.stop(5).color }
                GradientStop { position: shape.stop(6).position; color: shape.stop(6).color }
                GradientStop { position: shape.stop(7).position; color: shape.stop(7).color }
            }
            RadialGradient {
                id: radialGradient
                centerX: shape.radial ? shape.area.x + shape.spec.center[0] * shape.area.width : 0
                centerY: shape.radial ? shape.area.y + shape.spec.center[1] * shape.area.height : 0
                centerRadius: shape.radial ? shape.spec.radius * Math.max(shape.area.width, shape.area.height) : 0
                focalX: centerX
                focalY: centerY
                GradientStop { position: shape.stop(0).position; color: shape.stop(0).color }
                GradientStop { position: shape.stop(1).position; color: shape.stop(1).color }
                GradientStop { position: shape.stop(2).position; color: shape.stop(2).color }
                GradientStop { position: shape.stop(3).position; color: shape.stop(3).color }
                GradientStop { position: shape.stop(4).position; color: shape.stop(4).color }
                GradientStop { position: shape.stop(5).position; color: shape.stop(5).color }
                GradientStop { position: shape.stop(6).position; color: shape.stop(6).color }
                GradientStop { position: shape.stop(7).position; color: shape.stop(7).color }
            }

            // Inside the border, which keeps its colour; over the picture instead
            // while one shows.
            Rectangle {
                anchors.fill: parent
                anchors.margins: root.border.width
                visible: root.stateLayer.a > 0 && !d.pictureShown
                color: root.stateLayer
                radius: Math.max(0, root.radius - root.border.width)
            }
        }
    }

    // Over the fill or gradient, inside the border. Made only with a picture,
    // so a surface without one costs nothing more.
    Loader {
        id: pictureLoader
        anchors.fill: parent
        active: d.showsPicture
        sourceComponent: Item {
            readonly property alias image: pictureImage
            readonly property alias shown: pictureFrame.visible

            // The corners masked as LogosArtwork's are.
            Item {
                id: pictureFrame
                anchors.fill: parent
                anchors.margins: root.border.width
                visible: pictureImage.status === Image.Ready
                clip: true
                layer.enabled: visible && d.innerRadius > 0
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: pictureMask
                }

                Image {
                    id: pictureImage
                    x: d.area.x - pictureFrame.x
                    y: d.area.y - pictureFrame.y
                    width: d.area.width
                    height: d.area.height
                    source: root.picture
                    // The screen's pixels: never read again as the area
                    // resizes, and what a host painting the rest of the
                    // window asks for too. Qt multiplies the size it asks a
                    // provider, an SVG or a PDF for by the pixel ratio itself.
                    sourceSize: d.scaledByQt
                                ? Qt.size(Screen.width, Screen.height)
                                : Qt.size(Screen.width * Screen.devicePixelRatio,
                                          Screen.height * Screen.devicePixelRatio)
                    fillMode: Image.PreserveAspectCrop
                    // Qt's image cache is one per process: a host's picture
                    // there would reach every engine, apps' too.
                    cache: false
                    asynchronous: true
                }

                Rectangle {
                    anchors.fill: parent
                    visible: root.stateLayer.a > 0
                    color: root.stateLayer
                }
            }

            Rectangle {
                id: pictureMask
                anchors.fill: pictureFrame
                radius: d.innerRadius
                visible: false
                antialiasing: true
                layer.enabled: pictureFrame.layer.enabled
                layer.smooth: true
                layer.samples: 4
            }
        }
    }

    QtObject {
        id: d

        readonly property var spec: root.slot.length > 0 && Theme.gradients[root.slot]
                                    ? Theme.gradients[root.slot] : null
        readonly property var noGradient: ({ type: "linear", angle: 90, stops: [
            { position: 0, color: "transparent" }, { position: 1, color: "transparent" } ] })
        readonly property bool spansWindow: root.slot === "background"
        readonly property bool hasPicture: root.picture.toString().length > 0
        readonly property real innerRadius: Math.max(0, root.radius - root.border.width)
        // Without a mask, a rounded surface shows its fill or gradient.
        readonly property bool showsPicture: hasPicture && (innerRadius <= 0 || root._masks)
        readonly property bool pictureShown: pictureLoader.item !== null && pictureLoader.item.shown
        // QQuickPixmap::isScalableImageFormat: what Qt asks for at the pixel ratio.
        readonly property bool scaledByQt: {
            const url = root.picture.toString()
            const path = url.split(/[?#]/)[0]
            return url.startsWith("image:") || path.endsWith("svg") || path.endsWith("svgz")
                || path.endsWith("pdf")
        }

        // The area the gradient and the picture span, in this item's coordinates.
        readonly property rect area: {
            if (!spansWindow)
                return Qt.rect(0, 0, root.width, root.height)
            const w = Theme.windowSize.width > 0 ? Theme.windowSize.width : root.Window.width
            const h = Theme.windowSize.height > 0 ? Theme.windowSize.height : root.Window.height
            return Qt.rect((-Theme.windowOffset.x - origin.x) / scale.x,
                           (-Theme.windowOffset.y - origin.y) / scale.y,
                           w > 0 ? w / scale.x : root.width, h > 0 ? h / scale.y : root.height)
        }

        // The page this view paints, counted on Theme for followsPage.
        readonly property bool paintsPage: root.slot === "background" && !root.followsPage && root.visible
        property bool counted: false
        onPaintsPageChanged: count()
        function count() {
            if (paintsPage === counted)
                return
            Theme._backgroundPages += paintsPage ? 1 : -1
            counted = paintsPage
        }

        // Where the item is in its window, and its scale there, kept while a
        // gradient or a picture spans the window: any ancestor moving, resizing or scaling,
        // a page sliding in, a popup growing, moves it. A rotation, or an
        // ancestor's `transform` list, isn't followed.
        property point origin: Qt.point(0, 0)
        property point scale: Qt.point(1, 1)
        property var watched: []
        // A scaled ancestor scales about its transform origin, by default
        // its centre, so its size moves what it holds too.
        readonly property var moves: ["xChanged", "yChanged", "widthChanged", "heightChanged",
                                      "scaleChanged", "rotationChanged", "transformOriginChanged"]
        readonly property bool tracking: spansWindow && (root.hasGradient || showsPicture)
        onTrackingChanged: watch()
        function place() {
            const o = root.mapToItem(null, 0, 0)
            const e = root.mapToItem(null, 1, 1)
            origin = o
            scale = Qt.point(e.x - o.x > 0 ? e.x - o.x : 1, e.y - o.y > 0 ? e.y - o.y : 1)
        }
        function watch() {
            for (let i = 0; i < watched.length; ++i) {
                try {
                    for (const signal of moves)
                        watched[i][signal].disconnect(place)
                    watched[i].parentChanged.disconnect(watch)
                } catch (e) {
                    // Destroyed since: its connections went with it.
                }
            }
            const list = []
            if (tracking) {
                for (let a = root; a; a = a.parent) {
                    for (const signal of moves)
                        a[signal].connect(place)
                    a.parentChanged.connect(watch)
                    list.push(a)
                }
                place()
            }
            watched = list
        }
    }

    Component.onCompleted: {
        d.count()
        d.watch()
    }
    Component.onDestruction: {
        if (d.counted)
            Theme._backgroundPages -= 1
    }
}
