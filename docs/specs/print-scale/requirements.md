# Print scale: requirements

Mapsmith prints a map at 1 inch per grid square. It detects the grid; the user
can override the scale when detection is wrong or fails.

## R1 Showing the scale
- R1.1 The inspector's Scale section says where the scale came from: the
  detected grid, the file's own resolution, or nothing found.
- R1.2 It shows the selected map's size in pixels.

## R2 Entering the scale
- R2.1 The user can enter the scale as pixels per square, or as the number of
  1-inch squares across or down the map. Each field shows the detected value
  as its placeholder and, once a scale is entered, the value that scale gives.
  The fields have a border, also while the scale is detected, so they don't look
  like the facts beside them (#113).
- R2.1.1 Squares are counted on the part of the map that is printed, so after a
  crop the count is the crop's. A crop doesn't change the scale, and a typed
  count doesn't move the crop (#131). While the map is shown turned to fit the
  pages better, a line below the fields says which way the squares across run: the
  number being typed stays in full view above the keyboard.
- R2.2 What is typed is used once typing pauses (0.6 s) or on Return, so typing
  150 doesn't recalculate the pages at 1 and 15 along the way.
- R2.2.1 What is typed stays in the field until typing ends, however quickly it is
  typed: nothing that is drawn again meanwhile brings an older number back. The
  margin, the narrowest strip and the ink prices and pages do the same (#115).
- R2.2.2 A decimal counts with a period and with a comma, in every region. Only
  where it is the region's own thousands separator and can be one, as 1,234 in the
  US or 1.234 in Germany, does it separate thousands. Text that is no number is refused, never cut off at a sign, a letter
  or a space (1a2 isn't 1); a price may have its currency beside it. A field for whole numbers refuses a decimal. The margin takes 0 to 2 in and
  the narrowest strip 0 to 100 in, and the scale less than 10,000, so 1.500 typed where it means fifteen hundred
  is refused.
- R2.2.3 On an iPad the keyboard on the screen stays when the next number field is tapped (#142). Number pads don't do
  that there, so the fields ask for the keyboard with digits and punctuation.
- R2.3 An entry that gives no usable scale (zero, negative, empty squares) is
  ignored. Clearing the field, or Use Detected Scale, goes back to the detected
  scale.

## R3 Cutting along the grid
- R3.1 Pages meet on the map's grid lines, so no square is cut in two between pages (#132). The Edges section has the
  switch, Cut pages along the grid, on from the start. The outer pages are as full as the lines allow.
- R3.2 Where no grid was found the switch is off, can't be turned on and says why, also when a scale is typed: the
  lines would be a guess. Such a map changes nothing that is stored, so the next map with a grid is cut along it.
- R3.3 When cutting anywhere takes fewer pages, the settings and a line under the map say how many, and what that
  leaves off if it is more. Where the settings are behind a button, the line says that the switch is in Settings.
- R3.4 When cutting along the grid takes more than ten pages across or down, and cutting anywhere doesn't, the map is
  cut anywhere, and both places say so.
- R3.5 The preview, the print, the PDF and the ink use the same pages.
- R3.6 The switch and Skip strips under are remembered for the next map and the next start. A stored value that can't
  be used counts as the default.
- R3.7 The line under the map that says an edge can be chosen by dragging comes only where a drag changes something: a
  seam can have one grid line to lie on, and then nothing moves. The settings say what is left off either way.
