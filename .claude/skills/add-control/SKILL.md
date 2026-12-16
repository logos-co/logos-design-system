---
name: add-control
description: Activate when creating, modifying, or extending a QML control or layout in this repo (src/qml/Logos/Controls/, src/qml/Logos/Layouts/). Covers base-class choice (extend Qt Quick Control vs use plain Control), public API design (open for extension, closed for modification), alias patterns for testability, unit tests, and storybook pages.
---

# Add or modify a control in logos-design-system

A control here is a QML file under `src/qml/Logos/Controls/` exposed via `qmldir`. Every new control must ship with a unit test and a storybook page; every public property and signal is API and changing it is a breaking change.

A piece of a page's skeleton (a bar, a pane arrangement, a scaffold) is a layout instead: it goes in `src/qml/Logos/Layouts/` (`Logos.Layouts`), its sizes in `LayoutTokens.qml` (`Theme.layouts.<layout>`), its storybook entry under "Layouts (not designed)". Everything below applies to it too, except the base class: a layout that only arranges other items is an `Item`, like Qt's own layouts (`LogosListDetail`, `LogosSidePanel`, `LogosSections`); one with chrome of its own is a `Control` (`LogosPageBar`). What a page puts inside those (rows, fields, a search toggle) is a control, even when it adapts to its width.

## 1. Pick the base class

Two options. The decision is "what behavior do I get for free?":

| Use | When | Examples in repo |
|---|---|---|
| **Extend a Qt Quick Control** (`TabButton`, `ComboBox`, `Slider`, `CheckBox`, …) | The component is conceptually a Qt-native control — has the same interaction model, semantics, accessibility | `LogosTabButton extends TabButton`, `LogosTabBar extends TabBar` |
| **Use plain `Control`** | The component is a custom composition (icon + label + chrome) without a direct Qt counterpart | `LogosButton` (extends `Control`, owns its own `MouseArea`) |

If you find yourself writing your own `MouseArea` + hover tracking + accessibility hooks for something that's clearly a button, you should be extending `AbstractButton`/`Button`/`TabButton` instead.

## 2. Public API design

Order at the top of the file:

```qml
TabButton {                   // or Control / AbstractButton / etc.
    id: root

    // 1. Public properties (with explicit types and defaults)
    property color activeColor: Theme.palette.primary
    property color inactiveColor: Theme.palette.textTertiary
    property url   iconSource: ""

    // 2. Public signals (only if the base class doesn't already have them)
    // signal pageChanged(int newPage)

    // 3. Read-only inspection aliases (last — for tests / tooling only)
    readonly property alias iconItem: iconHolder
    readonly property alias labelItem: labelText

    // 4. Defaults for inherited properties
    implicitHeight: Theme.controls.tab.height
    spacing: Theme.controls.tab.spacing
    leftPadding: Theme.spacing.small
    // ...

    // 5. Slot overrides (background, contentItem)
    background: Item {}
    contentItem: Item { ... }
}
```

Rules:

- **Type all properties** (`property color`, `property url`, `property int`, etc.). Untyped `property var` only when the value is genuinely heterogeneous.
- **Every configurable property has a default**. If a consumer doesn't set it, the control still renders correctly with theme tokens.
- **All defaults reference `Theme.*` tokens**. Never hardcode a color, size, spacing value, font size, radius or border width. Sizes shared between controls come from `Theme.size`; a size that belongs to one control gets a token in its `Theme.controls.<control>` group (`ControlTokens.qml`), with today's value as the default.
- **A control a theme may style** (`components` in docs/themes.md, e.g. `button`) reads its corners, outline and colours from `Theme.controls.<kind>`, not `Theme.palette`. A new kind or key is a `colour()` or `length()` in `styleGroups()` (ThemeStore.cpp), with a `StyleLabel` for each label on a colour it sets (judged on the surface it's actually drawn on: a hovered state with no fill of its own is on what's under it, which may need its own key; a surface drawn over another of the control's colours names it in `under`, and a hover or press drawn over the surface, not in its place, is `layered`; a placeholder or second label is `derives = false`), a `content` entry for a background that holds an app's own content, plus a `d.style()` with the same default in `ControlTokens.qml`, a row in the docs' table, and tests; `tst_ThemeComponents` checks the table, the two defaults, and that each key reaches its token.
- **Figma values are canonical, not approximations.** When a control's spec specifies a color or size that doesn't have an exact-matching token, **add the token first** rather than mapping to a "close enough" existing one — close-but-not-exact mappings drift away from the design over time and are hard to audit later. Add the raw value to `ColorPalette.qml` / `Spacing.qml` / `Typography.qml`, expose a semantic name on `DarkTheme.qml` (e.g., `surfaceRecessed`, `borderStrong`, `surfaceContrast`), then reference that semantic name from the control. Examples already in the palette: `gray350` / `gray355` / `gray370` were added when `LogosPaginator`'s figma needed `#515151` / `#595959` / `#1F1F1F` and no existing token matched.
- **Touch.** Under `Theme.touch` every tappable part is at least `Theme.size.touchTarget` (44) each way. Keep a small visual at its size and grow the area that takes the tap: insets and padding (`LogosIconButton`, `LogosInfoButton`), or the Basic style's own size formula with a `Theme.touch ? Theme.size.touchTarget : 0` floor (`LogosCheckbox`). Nothing may need hover or a double-click. A control that takes presses itself declares `LongPressToolTips { control: root }` (plus `source: mouseArea` if it clicks through an inner MouseArea), so at touch density a long-press opens its LogosToolTips and is not also a click. Add the control to the touch targets in `tests/tst_Density.qml`, and test its own touch sizes and long-press in its `tst_<Component>.qml`.
- **Public signals are part of the API contract**. Don't rely on inherited signals fired indirectly — declare your own if your control has a distinct event.

## 3. Open for extension, closed for modification

- Never expose a writable property whose semantics you can't promise to keep stable. Better to declare a new dedicated property than to leak an internal one.
- For every internal item that tests or external tooling need to inspect, add a **`readonly property alias <name>Item: <id>`**. Read-only — consumers can read state, never mutate. Examples: `indicatorItem` on `LogosTabBar`, `mouseAreaItem` on `LogosButton`, `placeholderItem` and `textInput` on `LogosTextField`.
- **An item the app gives a slot (`side`, `content`, `panel`, `body`) stays the app's.** Put it in your area; when it is replaced or cleared, take it out: clear the anchors you gave it, then `parent = null`, so the app can use it elsewhere. Never destroy it.
- **`background:` and `contentItem:` are extension points**. A consumer can override either to re-skin without touching your code. Keep their defaults minimal so overrides don't fight inherited rules.
- **Don't assign to inherited properties from `Component.onCompleted`** unless absolutely necessary. Declarative bindings are predictable; imperative writes from completion handlers are not (we hit several Qt-version-specific issues in this repo where `Component.onCompleted` fired unreliably).
- **Internal state and helper functions live in a `QtObject { id: d }` block, not at the root.** This keeps the public surface (top-level `id: root` properties / signals / `*Item` aliases) cleanly separated from implementation details. Reference helpers as `d.foo()` from bindings and handlers; never put leading-underscore functions at the top level. If tests need to reach internals, expose them with one alias (`readonly property alias _d: d`) and stop — that's the only door consumers should see, and the underscore prefix marks it as inspection-only.

  ```qml
  Control {
      id: root

      // Public properties / signals up top
      property int pageCount: 1
      signal pageRequested(int page)

      readonly property alias pagesItem: pagesRow
      readonly property alias _d: d  // expose internals for tests; not for app use

      QtObject {
          id: d
          function computedPages() { … }
          function request(page) { … }
      }

      // Bindings + handlers reference d.<name>
      contentItem: Repeater {
          id: pagesRow
          model: d.computedPages()
      }
  }
  ```

  Tests reach internals via `pager._d.computedPages()` / `pager._d.request(p)`. Application code shouldn't touch `_d`.

## 4. Known Qt 6 traps in this codebase

- **Group property sub-property assignments don't always re-fire bindings.** `icon.source: "..."` (where `icon` is `AbstractButton.icon`, a value-type group property) silently misses the change notification on some builds. If your control needs to react to icon presence, expose your own `property url iconSource: ""` and have the binding read that.
- **`Item.visible` returns *effective* visibility** (the AND of the ancestor chain), and Qt's `TestCase` is itself `visible: false`, so inside a test everything reports invisible. Don't make tests depend on `visible` unless the TestCase sets `visible: true`.
- **`Component.onCompleted` and `Timer { running: true }` are not always reliable** on lazily-realized children (delegates inside `Container`/`ListView`). If you need first-paint init, prefer setting the property to its target default (`property bool ready: true`) and accepting a small first-paint cost over relying on a deferred handler.
- **A `Row`, `Column`, `Flow` or `Grid` culls a child it holds hidden or zero-sized, and one that leaves it stays culled**: Qt never draws it again, though its geometry and `visible` look right (Qt 6.9, `qquickpositioners.cpp`; seen in this repo's tests). Don't move an app's item out of a positioner when the width class changes; keep it in one layout and change that layout instead, as `LogosDialog`'s footer and `LogosButtonRow` do (one `GridLayout`: a row, or a stack), or give it a cell of your own that stays in the positioner, as `PaneWithActions`' wrapping row does. A test for it checks a pixel with `grabImage`, not the geometry.
- **Synthesized mouse and touch events reach nothing in an invisible `TestCase`**, which is Qt's default (it is not the offscreen QPA). For real input, set `visible: true` on the TestCase and `waitForRendering(item)` after creating an item; otherwise drive the inner `MouseArea` through its `mouseAreaItem` alias: `btn.mouseAreaItem.clicked(null)`.

## 5. Unit tests

Every control gets `tests/tst_<Component>.qml`. The runner auto-discovers `tst_*.qml` — no registration step.

Skeleton:

```qml
import QtQuick
import QtTest

import Logos.Controls

TestCase {
    id: tc
    name: "LogosFoo"
    width: 400
    height: 200
    when: windowShown

    LogosFoo {
        id: foo
        // configure for the most common case
    }

    function init() {
        // reset state before each test
    }

    function test_<contract>() {
        // assert one thing
    }
}
```

Test design rules:

- **Test the contract, not the implementation.** Properties round-trip, signals emit, public state changes propagate to public state. Don't assert on private internals just because you can.
- **Prefer `tryCompare(obj, "prop", value)` over `tryVerify(function() { … })`**. The closure form is flakier across Qt versions.
- **Don't test `Item.visible`** in an invisible TestCase, the default (see §4). Test position, size, property values, or signal emission instead.
- **For mouse interactions**, either emit the signal directly on the inner `MouseArea` via the `mouseAreaItem` alias, or give the TestCase `visible: true` and use `mouseClick` / `mousePress` on rendered items. Long-press and other real-input behaviour needs the second.
- **For images/icons in tests**, use the bundled `qrc:/test-icon.png` (a 1×1 RGBA PNG in `tests/test-resources.qrc`). Don't put random URLs that produce `Cannot open` warnings.
- **For animation/timing**, set the configurable duration to 0 (`animationDuration: 0`) and assert the final state with `tryCompare`. Don't try to verify intermediate frames — that's irreducibly flaky.

Run:

```bash
nix run .#tests          # full output
nix flake check          # CI form
```

## 6. Storybook page

Every control gets `storybook/pages/<Component>Page.qml`. The page is a regular `Rectangle` with `color: Theme.palette.background` that hosts:

- A title section
- A "States" group showing variants (default, disabled, hovered, etc.)
- A "Try it" group with live knobs (sliders, switches, text fields) that mutate the control's properties

Required:

```qml
Rectangle {
    property string figmaUrl: ""   // Figma link; empty hides the toolbar button
    color: Theme.palette.background
    // ...
}
```

Then register in `storybook/main.qml`'s `pages` array:

```qml
{ section: "Controls", title: "LogosFoo", file: "LogosFooPage.qml" }
```

Use existing pages (`LogosTabBarPage.qml`, `LogosButtonPage.qml`) as templates.

## 7. Tokens and conventions

Follow Qt's official **[QML Coding Conventions](https://doc.qt.io/qt-6/qml-codingconventions.html)** for ordering of property declarations, indentation, signal handler naming, grouped properties, and JS function style. The rules below are the project-specific additions on top.

- **Always reference `Theme.palette.*`, `Theme.spacing.*`, `Theme.typography.*`, `Theme.size.*`, `Theme.controls.*`** — never hardcode hex/px values inside a control. `tests/check-size-literals.sh` (run when the tests build) fails on size literals; 0 and arithmetic on tokens are fine.
- **Use `LogosText`** for any text rendering (it carries the theme defaults). Reach for plain `Text` only if you're specifically overriding theme behavior.
- **camelCase** for properties, signals, ids, and functions (matches Qt's convention).
- **One control per file**; the file name matches the QML type name. `qmldir` registers `LogosFoo 1.0 LogosFoo.qml`.
- **Doc comment at the top** describing the public API and a short usage example. Mirror the format used in `LogosTabBar.qml`.
- **Object declaration order** (per Qt's convention): `id` first, then property declarations, then signal declarations, then JS functions, then object children, then signal handlers and states/transitions.

## 8. Phones, tablets and desktops

[docs/responsive.md](../../../docs/responsive.md) is the guide; for a control or layout:

- **Go by your own width**, `Theme.windowClass(width)`, never the window's. A part laid out inside a narrow column (a form's button row) takes the column's class.
- **No fixed widths**: fill what you're given, or `Math.min(preferred, parent.width - 2 * Theme.pageMargin(parent.width))`.
- **Popups**: a dialog places itself in its parent, a menu in its window. Popup `enter`/`exit` transitions run even when disabled: bind the property to `null` instead (`enter: d.phone ? d.slideIn : null`).
- **Desktop stays as it was**: compare renders of the storybook pages before and after.
- **Test each width class** in the component's own test file, and give it a scene in `tests/tst_PhoneFit.qml`, which checks nothing reaches past the sides of a 390 px phone and every tappable part is a fingertip each way. Its storybook page must pass `tests/tst_StorybookPhoneFit.qml` too: no red in the Preview window.

## 9. Pre-merge checklist

Before opening a PR for a new or modified control:

- [ ] No hardcoded colors, sizes, spacing, or font sizes — all values reference `Theme.*` tokens; new sizes added to `ControlTokens.qml` and pinned in `tests/tst_Tokens.qml`.
- [ ] Every configurable property is typed and has a sensible default.
- [ ] At touch density every tappable part is at least `Theme.size.touchTarget`, and nothing needs hover (`tests/tst_Density.qml` and the control's own test file).
- [ ] At a phone's width nothing reaches past the sides (`tests/tst_PhoneFit.qml`, the storybook's Preview).
- [ ] Internal items needed for tests/tooling are exposed as `readonly property alias <name>Item`.
- [ ] `background:` and `contentItem:` are overridable.
- [ ] `tests/tst_<Component>.qml` exists; `nix flake check` passes.
- [ ] `storybook/pages/<Component>Page.qml` exists and is registered in `main.qml`.
- [ ] `qmldir` updated with the new entry.
- [ ] The module's `CMakeLists.txt` `QML_FILES` updated.
- [ ] Doc comment at the top of the QML file documents the public API and shows a minimal usage example.
- [ ] If the control's API differs from the Qt base class (e.g., custom `iconSource` instead of `icon.source`), explain *why* in the doc comment.
