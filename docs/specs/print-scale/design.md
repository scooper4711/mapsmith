# Print scale: design

- `ScaleEntry` (MapsmithCore) is what the user typed: `pixelsPerSquare`,
  `squaresAcross` or `squaresDown`. `pixelsPerInch(mapSize:)` turns it into
  pixels per inch, nil when that isn't a positive, finite number;
  `squares(mapSize:pixelsPerInch:)` goes the other way for display.
- `AppModel.setScale(_:)` sets `manualPixelsPerInch` from an entry (nil clears
  it). Counts are of `printedPixelSize`, the crop's size or the whole map's. Only
  pixels per inch are kept, so a crop changes the count shown and not the scale.
- `NumberEntry` (MapsmithCore) is a number field's text and the number it stands
  for. A SwiftUI field bound to the number itself could be drawn again with an
  older number while keys arrived (#115), so the text is the field's own. A
  number passed on is awaited: when it comes back as the value, the text stays;
  a number set elsewhere replaces it.
  Typing is compared with the number last passed on or set elsewhere, not with
  the one last drawn, so a number typed and changed back is passed on too.
- `DecimalSign` (MapsmithCore) finds the decimal sign in what was typed, before
  the format's own reader, which takes the other region's sign for a thousands
  separator or stops at it: 85.5 became 85 in Norway. Thousands come in threes, so
  a single sign is the decimal one unless it is the region's own separator,
  exactly three digits follow it and one to three, not starting with a zero, come
  before. In Norway and France, which separate with a space, it always is. `RegionalFormat` is a number
  format that tells its region.
- `NumberField` is the SwiftUI field around it, for every number the user can
  change. `DeferredNumberField`, the three scale fields, passes a number on after
  0.6 s without a change (a `.task(id: text)` that sleeps), or at once on Return
  and when the field loses focus. All three take the model's value whenever that
  changes, so they stay in step.
- `GridLines` (MapsmithCore) is where a map's edges gather across and down, read
  once when the map is opened. `grid(spacing:)` places squares of any size on
  them, in microseconds, so the pages follow a typed scale at once. A line counts
  at its middle, weighted by the strength of its edges.
- `MapCut` (MapsmithCore) makes the plan and keeps the settings it was made with.
  With a grid that needs too many pages those are the settings without it. All
  that shows or makes pages takes both from there. `GridCost` compares the plan
  with the one cut anywhere; more is left off when the widest strip is wider,
  since that is the number the user sees.
- `EdgeSettings` (MapsmithCore) keeps the switch (`CutPagesAlongGrid`) and the
  narrowest strip (`SkipStripsUnderInches`) in the app's settings. Each is stored
  only when changed, so a later default reaches everybody else. Every window
  reads them when it opens, as it does the page setup.
