## 0.2.0

- Sheets have `detents`: medium, large, a height of your own, or the content's.
  A large sheet is as wide as the screen and opaque.
- Sheets move together with the list on them, and take a `GlassSheetHeader`.
- Buttons and other glass on top of glass are flat, as on iOS.
- Fixed: a short sheet ran ahead of the finger.
- Fixed: content of a sheet got padding for the status bar.

## 0.1.0

First release.

- Surfaces: `LiquidGlass`, `GlassGroup`.
- Buttons: `GlassButton`, `GlassMenuButton`.
- Navigation: `GlassTabBar`, `GlassSearchBar`.
- Controls: `GlassSwitch`, `GlassSlider`, `GlassSegmentedControl`.
- Presentation: `showGlassAlert`, `showGlassActionSheet`, `showGlassSheet`.
- A frosted fallback below iOS 26 and on other platforms.
