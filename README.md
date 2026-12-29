# native_glass_kit

Real iOS 26 Liquid Glass for Flutter. Surfaces are Apple's own `UIGlassEffect`,
controls are UIKit's own, and any Flutter widget can sit on the glass. Below
iOS 26 and on other platforms you get a frosted look drawn by Flutter, with the
same API.

<img src="doc/demo.gif" width="300" alt="A travel app with a glass tab bar, buttons, an action sheet and a sheet">

![Native glass in light and dark, and the frosted fallback](doc/themes.webp)

*Native in light, native in dark, and the fallback.*

## Why this one

- **Your widgets on real glass.** Icons, text and animations on the glass are
  Flutter's, so your design system still applies. When the glass turns light or
  dark to stand out from its backdrop, your content turns with it.
- **It behaves like a widget.** Dialogs, sheets and pages cover it, shadow
  included. It clips, fades and scales, and lists scroll when a drag starts on
  glass.
- **Pieces merge.** Neighbours in a `GlassGroup` flow into each other and share
  one native view.

## Setup

```sh
flutter pub add native_glass_kit
```

| | |
|---|---|
| Flutter | 3.38 or later |
| To build | Xcode 26 or later, iOS deployment target 15.0 or later |
| Native glass | iOS 26 and later |
| Fallback | iOS 15 to 18, Android, web, macOS, Windows, Linux |

Both Swift Package Manager and CocoaPods work.

Glass follows the device's light or dark mode. If your app has a theme of its
own, pass it on once:

```dart
MaterialApp(
  builder: (context, child) => GlassTheme(
    brightness: Theme.of(context).brightness,
    child: child!,
  ),
)
```

## Glass surfaces

```dart
LiquidGlass(
  shape: GlassShape.rounded(28),
  onTap: play, // Optional. Makes the glass react to touch.
  child: const Padding(
    padding: EdgeInsets.all(20),
    child: Text('Any widget'),
  ),
)

GlassGroup(
  spacing: 16, // Pieces closer than this start to merge.
  child: Row(
    spacing: 8,
    children: [
      GlassButton.icon(
        semanticLabel: 'Like',
        onPressed: like,
        icon: const Icon(Icons.favorite_border),
      ),
      GlassButton(onPressed: share, child: const Text('Share')),
    ],
  ),
)
```

## Components

| Widget | On iOS 26 and later |
|---|---|
| `LiquidGlass`, `GlassGroup` | `UIGlassEffect`, `UIGlassContainerEffect` |
| `GlassButton` | `UIGlassEffect`, with Flutter content |
| `GlassMenuButton` | `UIButton` with a `UIMenu` |
| `GlassTabBar` | `UITabBar`, plus an optional round button |
| `GlassSearchBar` | `UISearchTextField` on interactive `UIGlassEffect` |
| `GlassSwitch`, `GlassSlider`, `GlassSegmentedControl` | `UISwitch`, `UISlider`, `UISegmentedControl` |
| `showGlassAlert`, `showGlassActionSheet` | `UIAlertController` |
| `showGlassSheet` | A Flutter route on `UIGlassEffect` |

<img src="doc/controls.webp" width="300" alt="All the controls over a striped background">

### Tab bar

```dart
Scaffold(
  extendBody: true, // Lets the page run under the glass.
  body: pages[index],
  bottomNavigationBar: GlassTabBar(
    selectedIndex: index,
    onTap: (i) => i == index ? scrollToTop() : open(i),
    tabs: const [
      GlassTab(
        label: 'Home',
        icon: GlassIcon.symbol('house', fallback: Icons.home),
      ),
      GlassTab(label: 'Inbox', icon: GlassIcon.icon(Icons.inbox), badge: '3'),
    ],
  ),
)
```

### Sheet

```dart
showGlassSheet<void>(
  context: context,
  header: const GlassSheetHeader(title: Text('Filters')),
  detents: const [GlassSheetDetent.medium(), GlassSheetDetent.large()],
  builder: (context) => ListView(children: filters),
);
```

Without `detents` a sheet is as high as its content. A list without a
controller of its own moves together with the sheet. Around Material widgets
such as `TextField`, put a `Material(type: MaterialType.transparency)`.

### Segments in your own style

```dart
LiquidGlass(
  child: GlassSegmentedControl(
    selectedIndex: tab,
    onChanged: open,
    style: const GlassSegmentStyle(
      height: 54,
      textStyle: TextStyle(fontFamily: 'Inter', fontSize: 15),
      selectedTextStyle: TextStyle(color: Colors.white),
      detailStyle: TextStyle(fontSize: 13),
      trackColor: Colors.transparent, // Shows the glass.
      selectedColor: Colors.white24,
    ),
    segments: const [
      GlassSegment('Upcoming', detail: '3'),
      GlassSegment('Live', detail: '43', dotColor: Colors.green),
      GlassSegment('Past'),
    ],
  ),
)
```

It stays a `UISegmentedControl`: the choice lifts into a lens and follows the
finger.

### Icons in native controls

Tabs, menus and segments are drawn by UIKit, so they take a `GlassIcon` instead
of a widget: an SF Symbol (`.symbol`), an icon font (`.icon`), a picture
(`.image`) or anything you draw yourself, such as an SVG (`.raster`).

For a bar with icons only, set `showLabels: false`. Keep the labels: screen
readers read them out. `tintSelected: false` leaves the open tab black or white
like the others, and `GlassIcon.avatar` cuts a photo to a circle.

## Good to know

- **Long lists.** Every `LiquidGlass` outside a group is a native view, and
  native views cost frame time. Avoid one per row, or use
  `LiquidGlass(native: false)` there.
- **Sheets are Flutter routes.** A native sheet would need a second Flutter
  engine, which can't share your app's state.
- **Glass stretches.** Held and pulled, a button follows the finger by up to
  some 20 points, as on iOS, and covers a close neighbour. Set
  `isInteractive: false` on pieces that sit side by side, such as choices.
- **Glass on glass is flat.** On a sheet or a card of glass, buttons and other
  glass turn into plain fills, much as iOS does it. `native: true` draws real
  glass there anyway.
- **Glass needs a backdrop.** Over a plain color there is little to refract.
- **Accessibility.** Native glass follows Reduce Transparency and Increase
  Contrast by itself. The fallback follows Increase Contrast.
- **Not covered yet.** Native glass on macOS, a tab bar that shrinks on scroll,
  and native navigation bars.
- **Tested on** the iOS 26.5 simulator, with Flutter 3.38.6 and 3.50.4. A
  physical iPhone and iOS 27 have not been tested yet.
