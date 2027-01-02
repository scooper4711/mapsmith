# Mapsmith's architecture

This page describes the code at commit `08b90e8`. The details of each feature are in [docs/specs](docs/specs); this page
shows how the parts fit together.

## In short

Mapsmith opens a PDF or an image of a battle map, finds how many pixels one grid square is, and cuts the map into pages
that print at one inch per square. It is two apps, one for the Mac and one for the iPad and iPhone, built from the same
two modules. `MapsmithCore` does the work on maps, pages and ink and has no screens; `MapsmithUI` holds both apps, their
windows and everything that talks to the system. Each window has one `AppModel` with everything about its open map.
Mapsmith itself uses no network: the maps come from files, other apps, or the library that Scrollkeeper shares.

## Components

What Mapsmith exchanges with the world around it. An arrow means "gives data to".

```mermaid
flowchart TB
    files["Files, drops, the clipboard"]
    folder[("Scrollkeeper's shared folder")]
    keeper["Scrollkeeper"]
    mapsmith["Mapsmith"]
    settings[("Its own settings")]
    copies[("Copies of dropped maps")]
    printer["The system's print panel"]
    pdf["Exported PDF"]

    files --> mapsmith
    folder --> mapsmith
    keeper --> folder
    keeper <--> mapsmith
    mapsmith <--> settings
    mapsmith <--> copies
    mapsmith --> printer
    mapsmith --> pdf
```

| Component | What it is |
| --- | --- |
| `MapsmithCore` | Maps, scale, pages, ink. No screens |
| `MapsmithUI` | Both apps, their windows, printing, drops, the clipboard |
| `TablesideShared`, from tabletop-kit | What several Toolkit apps do alike. Mapsmith uses the Scrollkeeper bridge, paper sizes, the saved page setup, actual-size printing on the iPad, and settings storage |
| `AppNotices`, from tabletop-kit | The About screen and the empty window's "Open a Map" view |
| Scrollkeeper | Downloads the maps the user owns on paizo.com. Mapsmith never contacts Paizo itself |

**What Mapsmith takes from the other apps:** Scrollkeeper's list of maps, its downloads, and the links in which it
reports a download. **What it gives:** links that ask Scrollkeeper for a map. The contract is in tabletop-kit's
[COOPERATION.md](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#scrollkeepers-shared-folder).

## Dependency graph

Which target depends on which. An arrow means "depends on".

```mermaid
flowchart TB
    MapsmithCore --> TablesideShared
    MapsmithUI --> MapsmithCore
    MapsmithUI --> AppNotices
    MapsmithUI --> TablesideShared
    Mapsmith --> MapsmithUI
    MapsmithCoreTests --> MapsmithCore
    MapsmithCoreTests --> TablesideShared
    MapsmithWindowTests --> MapsmithUI
    MapsmithWindowTests --> MapsmithCore
```

These lines are the output of this command, run in the root of the repository:

```sh
swift package dump-package |
  jq -r '.targets[] | .name as $from | .dependencies[] | "\($from) --> \((.byName // .product)[0])"'
```

`Mapsmith` is the Mac app. The iPad and iPhone app isn't in `Package.swift`: it is `ios/Mapsmith.xcodeproj`, which links
`MapsmithUI` and has the UI tests, `MapsmithUITests`. Each of the two apps has a `Package.resolved` of its own, and CI
checks with `scripts/check-package-resolved.sh` that they agree.

Both entry points only start `MapsmithApp`. There are two types of that name: `MapsmithApp.swift` has the Mac's, and
`PadApp.swift` the one for the iPad and iPhone.

## Subsystems

The six subsystems. An arrow means "uses code of".

```mermaid
flowchart TB
    window["The window"]
    opening["Opening files"]
    scale["Map and scale"]
    ink["Ink cost"]
    output["Print and export"]
    pages["Crop and pages"]

    window --> opening
    window --> scale
    window --> ink
    window --> output
    window --> pages
    ink --> pages
    ink --> output
    output <--> pages
    scale --> pages
```

Three of these arrows are smaller than they look. Map and scale takes only the constant `pointsPerInch` from the pages.
Ink cost takes the turning of an image and an error type from the export, and the crop takes that error type too.

**Subsystems aren't modules.** Most of them have parts in both `MapsmithCore` and `MapsmithUI`, so each table of parts
below has a column that says which: "Core" or "UI".

| Subsystem | Responsible for | Not responsible for |
| --- | --- | --- |
| **The window** | Holding the state of one open map and showing it | The calculations |
| **Opening files** | Turning a command, a drop, the clipboard, another app or Scrollkeeper into a file | Reading the map in the file |
| **Map and scale** | The maps in a file, their pixels, the size of a grid square | What the user typed, which the window keeps |
| **Crop and pages** | Which part is printed, and how it is cut into pages | Drawing and printing |
| **Print and export** | The paper, the printer, the pages as a PDF | Where the pages are cut |
| **Ink cost** | How much ink the pages need, and what it costs | What the printer does |

| Subsystem | Owns | Where it runs |
| --- | --- | --- |
| **The window** | The open map and everything chosen for it, until it closes | Main actor; cutting a zoomed map in a background task |
| **Opening files** | Files waiting for a window, the Open Recent list, copies of dropped maps | Main actor; dropped data is saved on the thread the system delivers it on |
| **Map and scale** | Nothing | Loading, the grid and the thumbnails in background tasks. Listing the maps in a file, and finding the grid's lines for a crop, on the main actor |
| **Crop and pages** | Nothing: a plan is worked out, never stored | Plain values, for any thread; today the main actor asks for them |
| **Print and export** | The page setup on the Mac; the paper, margin and printer on the iPad | The PDF in a background task, the rest on the main actor |
| **Ink cost** | The ink prices for each printer | The estimate in a background task, the prices on the main actor |

### The window

`AppModel` is the state of one window: the open file, the chosen map, its scale, the crop and the settings. The views
read it from the environment. The plan is worked out each time a view asks for it, so it can't be out of date.

The views, which are the same on every device. An arrow means "shows".

```mermaid
flowchart LR
    content["ContentView"]
    inspector["SettingsInspector"]
    preview["TilePreviewView"]
    list["MapListView"]
    printer["PrinterSection"]
    check["GridCheckToggle"]
    cost["InkCostRow"]
    crop["CropView"]

    content --> inspector
    content --> preview
    content --> list
    inspector --> printer
    inspector --> check
    inspector --> cost
    preview --> crop
```

| Part | Module | Responsible for |
| --- | --- | --- |
| `AppModel` | UI | The state of the window, and asking the other subsystems for their work |
| `DocumentWindow`, `PadRootView` | UI | The window around `ContentView`: one for each file on the Mac, one that shows the newest file on the iPad |
| `TilePreviewView`, `CropView` | UI | Drawing the map with its pages or its crop, and following a drag |
| `ZoomableMap`, `ShownMap`, `SharpMapPart`, `MapZoom`, `MapMiddle`, `NewestCut`, `CutQueue` | UI, Core | Zooming, scrolling, sharp visible part |
| `SettingsInspector`, `PrinterSection`, `InkCostRow` | UI | The settings and results beside the map |
| `GridCheckToggle`, `GridCheckOverlay` | UI | Red squares over the map, to check the scale by eye |
| `NumberField`, `DeferredNumberField` | UI | The number fields, around the core's `NumberEntry` |

What differs between the devices goes in through `DocumentActions`: for "Open", the Mac shows a panel and the iPad a
file browser.

### Opening files

Every way in ends at `DocumentRouter`. An arrow means "sends a file to".

```mermaid
flowchart LR
    commands["Open and Open Recent"]
    system["Finder, Files, other apps"]
    drop["MapDrop"]
    clipboard["ClipboardWatcher"]
    bridge["ScrollkeeperBridge"]
    router["DocumentRouter"]
    window["The window"]

    commands --> router
    system --> router
    drop --> router
    clipboard --> router
    bridge --> router
    router --> window
```

A drop or the clipboard can hold data without a file, and that data is saved as one first. An arrow means "calls".

```mermaid
flowchart LR
    drop["MapDrop"]
    clipboard["ClipboardWatcher"]
    choice["ClipboardMap"]
    store["DroppedImageStore"]

    drop --> store
    clipboard --> store
    clipboard --> choice
```

| Part | Module | Responsible for |
| --- | --- | --- |
| `DocumentRouter` | Core | Handing out each file once. The Mac has one router for the app, the iPad one for each window |
| `MapDrop` | UI | Taking the file from a drag, or its data when there is no file behind it |
| `ClipboardWatcher` | UI | Whether the clipboard holds a map, without reading it until the command is chosen |
| `ClipboardMap` | Core | Which of the clipboard's files or data to open |
| `DroppedImageStore` | Core | Saving dropped and pasted data under a name that is free |
| `ScrollkeeperBrowser` | UI | Searching the user's maps through the kit's `ScrollkeeperBridge` |
| `RecentDocuments` | Core | The Mac's Open Recent list, on top of the system's |

More: [multiple-documents](docs/specs/multiple-documents/design.md),
[open-from-scrollkeeper](docs/specs/open-from-scrollkeeper/design.md).

### Map and scale

The app stands on this part. A wrong scale prints a useless map and nothing says so, while a grid that isn't found only
asks the user to type a number. When it isn't sure, it refuses.

How a map is found and measured. An arrow means "calls".

```mermaid
flowchart TB
    model["AppModel"]
    items["MapItem"]
    finder["PDFMapFinder"]
    analysis["MapAnalysis"]
    loader["MapLoader"]
    detector["GridDetector"]
    gray["GrayImage"]
    lines["GridLines"]

    model --> items
    model --> analysis
    items --> finder
    analysis --> loader
    analysis --> detector
    analysis --> lines
    detector --> gray
    lines --> gray
```

Which scale is used. An arrow leads to the next question or to the answer.

```mermaid
flowchart TB
    typed(["Has the user typed one?"])
    detected(["Was a grid found?"])
    stated(["Does the file state one?"])
    useTyped["Use the typed scale"]
    useDetected["Use the grid"]
    useStated["Use the file's own scale"]
    none["No pages until one is typed"]

    typed -- "yes" --> useTyped
    typed -- "no" --> detected
    detected -- "yes" --> useDetected
    detected -- "no" --> stated
    stated -- "yes" --> useStated
    stated -- "no" --> none
```

| Part | Module | Responsible for |
| --- | --- | --- |
| `MapItem` | Core | The list of maps in a file |
| `PDFMapFinder` | Core | The large images on a PDF's pages. A PDF without any gives its whole pages |
| `MapLoader` | Core | A map's pixels at the resolution of its image, within limits, its thumbnail, and the scale the file states |
| `GridDetector`, `GrayImage` | Core | The size of a square, from the strength of the edges |
| `GridLines`, `MapGrid` | Core | Where the lines lie at any scale, without the picture; one grid for the squares, the crop and the pages |
| `MapAnalysis`, `ScaleSource` | UI | Loading a map, asking for its grid, and falling back to the file's scale |
| `ScaleEntry`, `NumberEntry` | Core | What a typed scale means, and keeping typed digits while the screen redraws |
| `DecimalSign`, `RegionalFormat` | Core | A typed decimal counts with a period and with a comma |

More: [print-scale](docs/specs/print-scale/design.md).

### Crop and pages

How the map is cut into pages. An arrow means "gives data to".

```mermaid
flowchart TB
    grid["The grid's lines"]
    handle["CropHandle"]
    setup["PrintSetup"]
    crop["MapCrop"]
    page["PageGeometry"]
    edges["EdgeSettings"]
    cut["MapCut"]
    planner["TilePlanner"]
    plan["TilePlan"]

    grid --> crop
    grid --> cut
    edges --> cut
    handle --> crop
    setup --> page
    crop --> cut
    page --> cut
    cut --> planner
    planner --> plan
```

| Part | Module | Responsible for |
| --- | --- | --- |
| `MapCrop`, `CropHandle` | Core | The printed part in whole pixels, snapped to the grid; what dragging a handle does |
| `PageGeometry` | Core | The paper and the part of it the printer can print on |
| `TilePlanner` | Core | The pages, with the map upright or turned, whichever takes fewer; on a tie, the one that leaves less off. It refuses more than ten across or down. `GridAxisCut` is its cut with every seam on a grid line |
| `MapCut`, `GridCost` | Core | The plan to use: along the grid, or anywhere when that takes too many pages. What the grid costs in pages, in words |
| `EdgeSettings` | Core | The two remembered choices: skipping narrow strips and cutting along the grid |
| `LeftOff` | Core | What a plan leaves off the edges and the pages that saves, in words |
| `TrimDrag`, `TrimTravel` | Core | Moving the map under the pages when a thin edge strip is left out |

### Print and export

One plan feeds the preview, the PDF and the ink estimate, so all three show the same pages. An arrow means "gives data
to".

```mermaid
flowchart TB
    plan["TilePlan"]
    preview["TilePreviewView"]
    exporter["TileExporter"]
    ink["InkCoverageEstimator"]
    setup["PrintSetup"]
    file["TilesPDF"]

    plan --> preview
    plan --> exporter
    plan --> ink
    exporter --> setup
    exporter --> file
```

| Part | Module | Responsible for |
| --- | --- | --- |
| `TileExporter` | Core | A PDF with one page for each tile, at true scale, inside the printable area |
| `PrintSetup` | UI | The paper and the print panel. The Mac's keeps an `NSPrintInfo` for each window; the iPad's a paper, a margin and a printer |
| `TilesPDF` | UI | The PDF as a document the system can save |

More: [ipad-app](docs/specs/ipad-app/design.md).

### Ink cost

How the pages become an amount of money. An arrow means "gives data to".

```mermaid
flowchart TB
    plan["TilePlan"]
    coverage["InkCoverageEstimator"]
    supplies["PrinterSupplies"]
    set["InkSet"]
    book["InkPriceBook"]
    cost["InkCostRow"]

    plan --> coverage
    supplies --> set
    set --> book
    coverage --> cost
    book --> cost
```

| Part | Module | Responsible for |
| --- | --- | --- |
| `InkCoverageEstimator` | Core | How much of each ink the pages need |
| `PrinterSupplies` | UI | The cartridges a printer reports to the Mac. The iPad gets no such list and starts with four inks |
| `PrinterSupply` | Core | What one reported cartridge is: its name and its ink |
| `InkEstimate` | UI | The estimate with the plan it was made for, so an old one isn't shown |
| `InkSet` | Core | What each cartridge costs and yields, and so what the pages cost |
| `InkPriceBook` | Core | Keeping one set for each printer |

More: [ink-cost](docs/specs/ink-cost/design.md).

## How data moves

In these diagrams a solid arrow is a request and a dashed one its answer.

### From a file to pages

What happens between opening a file and seeing its pages. A file with one map needs no choice.

```mermaid
sequenceDiagram
    participant Model as AppModel
    participant Analysis as MapAnalysis
    participant Detector as GridDetector
    participant Planner as TilePlanner

    Note over Model: The router hands it a file
    Model->>Model: list the maps in the file
    Note over Model: The user chooses one
    Model->>Analysis: load it, off the main thread
    Analysis->>Detector: how large is a square?
    alt a grid is found
        Detector-->>Analysis: pixels per square
    else no grid
        Detector-->>Analysis: why not
        Analysis->>Analysis: use the file's own scale, if it has one
    end
    Analysis-->>Model: the map, a preview and the scale
    Model->>Planner: cut it into pages, through MapCut
    Planner-->>Model: the plan
```

### From pages to paper

How the plan reaches the printer at its true size.

```mermaid
sequenceDiagram
    participant Model as AppModel
    participant Exporter as TileExporter
    participant Setup as PrintSetup
    participant System as Print panel

    Note over Model: The user chooses Print
    Model->>Exporter: the printed part, the plan and the page
    Note over Exporter: Off the main thread
    Exporter-->>Model: a PDF, one page for each tile
    Model->>Setup: print the PDF
    Setup->>System: at 100%, without scaling
```

Export makes the same PDF and asks where to save it.

### A map from Scrollkeeper

On the Mac, Scrollkeeper stays in the background and hands the map over:

```mermaid
sequenceDiagram
    participant Browser as ScrollkeeperBrowser
    participant Bridge as ScrollkeeperBridge
    participant Keeper as Scrollkeeper
    participant Router as DocumentRouter

    Browser->>Bridge: which maps are there?
    Bridge-->>Browser: the list in the shared folder
    Note over Browser: The user chooses a map
    Browser->>Bridge: open it
    alt already downloaded
        Bridge->>Router: its files
    else not downloaded yet
        Bridge->>Keeper: a link that asks for the map
        Keeper-->>Bridge: links that report the progress
        Keeper->>Router: the files, once downloaded
    end
```

On the iPad and iPhone Scrollkeeper takes no requests in the background. For a map that isn't downloaded, Mapsmith
switches to Scrollkeeper, and the map can be opened once it is in the shared folder.

## Rules that hold it together

- **`MapsmithCore` imports no SwiftUI, AppKit or UIKit**, and never `MapsmithUI`. So it runs the same on every platform
  and in the unit tests.
- **Logic goes into `MapsmithCore`.** Only the core has unit tests and a coverage limit; the screens have UI tests, and
  `MapsmithWindowTests` tests `AppModel` and resizes a Mac window that is never shown. CI skips the window: run those by
  hand on a Mac.
- **The pages are made from the same pixels as the preview.** `MapLoader` keeps the file's bytes, since the file can
  change while the map is open.
- **Nothing depends on the entry points.**
- **One platform's code has a file of its own where it can**, behind `#if os(macOS)` or `#if os(iOS)`.
- **Pixels count from the top left** in the crop, the grid and the tiles. `PageGeometry` and everything in a PDF count
  from the bottom left, as PDF does.
- **Only Scrollkeeper writes in the shared folder.** Mapsmith reads it.

These are agreements. `Package.swift` enforces only that the core can't import `MapsmithUI`; nothing checks the rest.

## What is stored where

| What | Where | Owner | Who else reads it |
| --- | --- | --- | --- |
| Ink prices, one set for each printer | Settings: `inkSet.` and the printer's name, as JSON | Ink cost | Older versions of Mapsmith |
| The last page setup, on the Mac | Settings: `pageSetup`, an archived `NSPrintInfo` | Print and export, through the kit's `PageSetupStore` | Older versions |
| The paper, margin and printer, on the iPad | Settings: `PaperChoice`, `PaperMarginInches`, `InkPrinterName`, `InkPrinterURL` | Print and export | Older versions |
| Skip strips under, and the grid switch | Settings: `SkipStripsUnderInches`, `CutPagesAlongGrid`, each only once changed | Crop and pages | Nobody |
| Copies of dropped and pasted maps | Files in `Dropped Maps`, in the caches folder. Mapsmith never deletes them; the system may | Opening files | Nobody |
| The Open Recent list, on the Mac | The system's list of recent documents | Opening files | The Dock's menu |
| The list of maps, covers and downloads | Files in the App Group | Scrollkeeper; Mapsmith only reads them | The other apps that use Scrollkeeper's library |
| A map's scale, crop and trimmed edges | Nowhere: they are gone when the map closes | The window | Nobody |

"Settings" are the app's own `UserDefaults`. The Mac and the iPad don't share them, and nothing goes to iCloud.

## Untidy spots

The modules have kept their shape, so there is no plan for a different one. These are the places to tidy when somebody
works there anyway:

- **`AppModel` does a lot**: opening, choosing, the crop, the ink estimate, and export and print. A next feature should
  bring its own type rather than add to it.
- **Some logic without a screen is in `MapsmithUI`**, where no unit test reaches it: `MapAnalysis`, `ScaleSource`
  and `InkEstimate`. They could move to the core as they are.
- **Turning an image, and the error for a failed image step, are the export's**, yet the crop, the ink estimate and
  the preview use them. This is why the crop and the export depend on each other.
- **The two `PrintSetup` types match only by agreement.** No protocol says what both must offer.
- **The iPad's `PrintSetup` uses `UserDefaults` directly**, while the ink prices go through the kit's `SettingsStorage`.
- **Two small rules exist twice**: fitting an image into a view (`TilePreviewView`, `CropView`), and preferring PNG
  (`MapDrop`, `ClipboardMap`).
