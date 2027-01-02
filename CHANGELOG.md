# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Pages meet on the map's grid lines, so no square is cut in two where you tape them together. When that takes more pages, Mapsmith says how many; the switch is Cut pages along the grid, under Edges in the settings
- Zoom in on the map and move around it, with two fingers, the buttons below the map or the View menu, to check the grid and the page edges up close

### Changed
- Skip strips under starts at 1.5 in instead of 1, so many maps need fewer pages, most of all on A4; type 1 to have it as before. Mapsmith now remembers the number you type
- The settings say how much of the map is left off at its edges and how many pages that saves, and the printed size no longer counts it
- When a map takes as many pages upright as turned, Mapsmith chooses the way that leaves less of it off
- When a thin edge strip is skipped, a line under the map says that you can drag it to choose the edge
- The red squares that check the scale stay on the map until you turn them off: the grid button you had to hold is now a switch, Show Grid, and the iPhone has it too
- On an iPhone held upright, Print comes right after Open in the toolbar, so it stays in view on every iPhone; what doesn't fit, such as Ink Prices and About, is under More. The file's name no longer takes room there

### Fixed
- When a map's picture file is replaced, changed or deleted while Mapsmith has it open, the pages still hold the map you see. Before, they could hold the new picture at the old scale
- After a crop, Squares across and Squares down count the part you see, not the whole picture, so a count you type gives the right scale
- After a crop, the settings show the size of the part you see as Cropped image size, not the whole picture's size
- When a map's pages can't be printed, Mapsmith says so instead of doing nothing
- The numbers you can change, such as Pixels per square and Margin, have a border, so they no longer look like the facts beside them
- A number typed very quickly, such as a margin or an ink price, no longer turns back into the old one
- A scale of 0, which Mapsmith can't use, no longer stays in the field; it shows the scale in use again
- You can type a decimal with a period or a comma, whatever your region uses: 85.5 no longer turns into 85 where a comma is usual, nor 85,5 where a period is
- On the iPad, the keyboard stays when you type a number and then tap the next number field
- Text that isn't one number, such as 1a2, is no longer taken for the number it starts with
- Margin, Skip strips under and the scale no longer take a number that no page or map could have

## [2.3.0] - 2026-12-31

### Added
- On the Mac and the iPad, hold the grid button beside Pixels per square to draw red squares of that size over the map and check the scale
- When a thin edge strip is skipped, drag the map to choose which edge loses it and where the page seams fall
- Crop the map to print only part of it, such as one area of a poster map or a map without its border or legend: the crop's edges snap to the grid, so the pages still start on a square
- On the iPad and iPhone, Open from Scrollkeeper is under Open in the toolbar while a map is open, and in the iPad's File menu with Open… (Shift-Command-O and Command-O)

### Fixed
- The grid of a map with faint grid lines between dark walls is found
- A map without grid lines, such as walls on a textured floor or walls all of one thickness, is no longer taken for a grid and printed at a wrong scale; Mapsmith uses the scale the file declares, or asks for one when it declares none
- The grid of a large map with thin grid lines, such as 43 or 58 squares across, is found at its true size instead of twice it or a little off
- A typed scale such as 85 px per square stays 85 instead of turning into 85.01 when you leave the field

[2.3.0]: https://github.com/scooper4711/mapsmith/releases/tag/v2.3.0

## [2.2.0] - 2026-12-06

### Added
- On an iPhone, a file of several maps opens on its first map, with the list of maps a tap away

### Fixed
- The printer picker now appears on the iPad, from the settings and from Ink Prices
- An A3 page counts as two A4 pages of ink
- On an iPhone, Mapsmith opens on the map and not on an empty list
- On an iPhone, Ink Prices shows each cartridge on two compact lines instead of tall rows that hid its name
- The grid of a map 30 squares across, such as a Flip-Mat with thin grid lines, is found instead of being taken for squares two or three times too big
- On the Mac, the printer and paper chosen in Page Setup are remembered the next time Mapsmith opens

[2.2.0]: https://github.com/scooper4711/mapsmith/releases/tag/v2.2.0

## [2.1.0] - 2026-11-21

### Added
- Add the About screen with Paizo's notices
- Add File › New from Clipboard
- Add the iPad app
- Let the Scrollkeeper bridge read only the shared library

### Fixed
- Ask Scrollkeeper on the iPad to download the chosen map

### Changed
- Update tabletop-kit to 1.11.4
- Time out CI jobs instead of waiting 6 hours
- Pin the GitHub actions to commit hashes
- Run the tests on the self-hosted Mac mini
- Require tabletop-kit 1.5.0
- Require tabletop-kit 1.4.1
- Drop the AI disclosure rule from CONTRIBUTING
- Number every build by the commits on main
- Number every build by the commits on main
- Use tabletop-kit 1.4.0
- Specify Mapsmith's About screen
- Read only Scrollkeeper's shared library for the map list
- Specify reading only Scrollkeeper's shared library
- Use the shared Scrollkeeper bridge from tabletop-kit
- Specify the shared Scrollkeeper bridge
- Share the app between the Mac and the iPad in MapsmithUI
- Add the iPad app spec

[2.1.0]: https://github.com/scooper4711/mapsmith/releases/tag/v2.1.0

## [2.0.0] - 2026-11-13

### Added
- Use tabletop-kit's shared empty window
- Call an unused cartridge "Exclude from estimate"
- Add a tooltip to the cartridge ink picker
- Price each ink cartridge individually
- Build Mapsmith for the Mac App Store
- Show the ink cost of a map in the inspector
- Estimate the ink a map needs and what it costs
- Read Scrollkeeper's library from the App Group

### Fixed
- Refuse a scale that needs more than ten pages across or down

### Changed
- Wrap a long help text line
- Say the ink settings only affect the cost estimate
- Explain unused cartridges and tighten the third-party note
- Explain where to find each cartridge's page yield
- Say what deleting the app leaves on a Mac
- Say where the review notes live and drop a wrong comment
- Use tabletop-kit 0.17.0
- Add ink cost spec
- Use tabletop-kit 0.16.0
- Use TablesideShared for Scrollkeeper's library
- Specify reading Scrollkeeper's shared library
- Welcome signed commits without requiring them
- Add a contributing guide

[2.0.0]: https://github.com/scooper4711/mapsmith/releases/tag/v2.0.0

## [1.2.1] - 2026-10-20

[1.2.1]: https://github.com/scooper4711/mapsmith/releases/tag/v1.2.1

## [1.2.0] - 2026-10-20

### Added
- Run Mapsmith in the App Sandbox
- Wait for typing to pause and scale by squares
- Ask Scrollkeeper for the map list and follow its status

### Fixed
- Switch the bundle ID to io.github.scooper4711.Mapsmith
- Keep Open from Scrollkeeper in front while it waits
- Open from Scrollkeeper in a window, not a sheet
- Bundle the universal binary from where SwiftPM built it

### Changed
- Specify running in the App Sandbox
- Specify entering the print scale
- Ask Scrollkeeper for the map list and show its progress
- Show the Open from Scrollkeeper sheet
- Say the maps are the ones you own
- Lead with printing any Paizo map you own on demand
- Allow trial release builds run by hand

[1.2.0]: https://github.com/scooper4711/mapsmith/releases/tag/v1.2.0

## [1.1.0] - 2026-10-15

### Added
- Skip edge strips under one inch by default
- Show and download maps that are not on disk yet
- Open maps from Scrollkeeper by name
- Read and search Scrollkeeper's list of owned maps

### Fixed
- Find the test bundle under newer SwiftPM layouts

### Changed
- Describe opening maps from Scrollkeeper
- Add open from Scrollkeeper spec
- Say the toolkit is Mac apps, two also on the iPad

[1.1.0]: https://github.com/scooper4711/mapsmith/releases/tag/v1.1.0

## [1.0.0] - 2026-10-15

### Added
- Initial release

[1.0.0]: https://github.com/scooper4711/mapsmith/releases/tag/v1.0.0
