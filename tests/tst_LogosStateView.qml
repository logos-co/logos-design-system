import QtQuick
import QtTest

import Logos.Theme
import Logos.Icons
import Logos.Controls
import LogosTests

TestCase {
    id: root
    name: "LogosStateView"
    width: 1100
    height: 600
    // Input can't reach anything in an invisible TestCase, the default.
    visible: true
    when: windowShown

    Component {
        id: errorView
        LogosStateView {
            height: 500
            kind: LogosStateView.Error
            title: "Couldn't load packages"
            message: "Check your connection and try again. If it keeps failing, the catalogue may be down."
            leftActions: [ LogosButton { text: "Details" } ]
            rightActions: [ LogosButton { text: "Try again" } ]
        }
    }

    Component {
        id: plain
        LogosStateView { height: 300; title: "No packages yet" }
    }

    function cleanup() {
        ThemeManager.select("dark")
        ThemeTestHelper.clearInstalled()
    }

    // A theme whose icon pack replaces info and warning.
    function installIcons() {
        const square = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><rect x="4" y="4" width="16" height="16"/></svg>'
        const path = ThemeTestHelper.outside("icons.theme.json")
        verify(ThemeTestHelper.writeFile(path, JSON.stringify({
            formatVersion: 1, id: "test.icons", name: "Icons", author: "tests", mode: "dark",
            icons: { info: square, warning: square }
        })))
        const res = ThemeManager.install(ThemeTestHelper.url(path))
        verify(res.ok, res.errors)
    }

    function create(component, properties) {
        const v = createTemporaryObject(component, root, properties)
        waitForRendering(v)
        return v
    }

    function test_kinds_data() {
        return [
            { tag: "empty",   kind: LogosStateView.Empty,   spinner: false, icon: LogosIcons.info,    colour: Theme.palette.textSecondary },
            { tag: "loading", kind: LogosStateView.Loading, spinner: true,  icon: "",                 colour: undefined },
            { tag: "error",   kind: LogosStateView.Error,   spinner: false, icon: LogosIcons.warning, colour: Theme.palette.error },
        ]
    }

    // Loading shows a spinner; the others an icon, in the error colour for Error.
    function test_kinds(data) {
        const v = create(plain, { width: 700, kind: data.kind })
        compare(v.spinnerItem.visible, data.spinner)
        compare(v.spinnerItem.running, data.spinner)
        compare(v.iconItem.visible, !data.spinner)
        if (!data.spinner) {
            compare(v.iconItem.source, data.icon)
            compare(v.iconItem.color, data.colour)
        }
    }

    function test_icon_shows_in_its_colour_data() {
        const rows = []
        for (const theme of ["dark", "test.light", "test.icons"]) {
            rows.push({ tag: theme + ", empty", theme: theme, kind: LogosStateView.Empty })
            rows.push({ tag: theme + ", error", theme: theme, kind: LogosStateView.Error })
        }
        return rows
    }

    // info and warning are white silhouettes, and a theme's icon pack paints
    // replacements in the same colour, so tinting works at default brightness.
    // CI's software renderer doesn't draw the tint, so there only the source
    // paint and brightness are checked.
    function test_icon_shows_in_its_colour(data) {
        if (data.theme === "test.icons")
            installIcons()
        verify(ThemeManager.select(data.theme))
        const v = create(plain, { width: 700, kind: data.kind })
        const icon = v.iconItem
        compare(icon.brightness, 0)
        if (data.theme === "test.icons")
            compare(String(ThemeTestHelper.iconImage(icon.source, 48, 48).colour), "#ffffff")
        else
            compare(ThemeTestHelper.iconFilePaints(icon.source), ["#ffffff"])
        if (icon.GraphicsInfo.api === GraphicsInfo.Software)
            return
        tryCompare(icon.imageItem, "status", Image.Ready)
        // The stem of the "i" and of the "!" cross the icon's centre.
        const at = icon.mapToItem(root, icon.width / 2, icon.height / 2)
        const drawn = grabImage(root).pixel(at.x, at.y)
        for (const channel of ["r", "g", "b"])
            fuzzyCompare(drawn[channel], icon.color[channel], 0.1, channel + " of " + drawn + ", not " + icon.color)
    }

    // No icon requires brightness compensation on the component.
    function test_icon_uses_default_brightness() {
        const v = create(plain, { width: 700, iconSource: LogosIcons.install })
        compare(v.iconItem.brightness, 0)
        v.iconSource = LogosIcons.warning
        compare(v.iconItem.brightness, 0)
    }

    function test_desktop_keeps_a_readable_width_and_a_centred_row() {
        const v = create(errorView, { width: 1000 })
        compare(v.titleItem.width, Theme.controls.stateView.maxWidth)
        fuzzyCompare(v.titleItem.mapToItem(v, 0, 0).x, (1000 - Theme.controls.stateView.maxWidth) / 2, 1)
        verify(!v.buttonRowItem.stacked)
        const details = v.leftActions[0], retry = v.rightActions[0]
        compare(details.mapToItem(v, 0, 0).y, retry.mapToItem(v, 0, 0).y)
        const used = retry.mapToItem(v, 0, 0).x + retry.width - details.mapToItem(v, 0, 0).x
        fuzzyCompare(details.mapToItem(v, 0, 0).x, (1000 - used) / 2, 1)
    }

    // On a phone it fills the page margins and its buttons stack, main last.
    function test_phone_fills_the_margins_and_stacks_its_buttons() {
        const v = create(errorView, { width: 390 })
        compare(v.titleItem.width, 390 - 2 * Theme.pageMargin(390))
        verify(v.buttonRowItem.stacked)
        const details = v.leftActions[0], retry = v.rightActions[0]
        tryCompare(retry, "width", v.titleItem.width)
        verify(retry.mapToItem(v, 0, 0).y > details.mapToItem(v, 0, 0).y)
    }

    function test_its_content_is_centred_vertically() {
        const v = create(plain, { width: 700 })
        const top = v.iconItem.mapToItem(v, 0, 0).y
        const bottom = v.titleItem.mapToItem(v, 0, 0).y + v.titleItem.height
        fuzzyCompare(top, v.height - bottom, 1)
    }

    function test_without_buttons_there_is_no_button_row() {
        const v = create(plain, { width: 700 })
        verify(!v.buttonRowItem.visible)
        verify(!v.messageItem.visible)
    }
}
