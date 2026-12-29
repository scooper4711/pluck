# Pluck's architecture

How Pluck is built today, read from the code at commit `20b969a`. What the app must do and how each part works in detail is in [`docs/specs`](docs/specs); this page shows the parts and how they hang together.

## In short

Pluck opens a PDF and gets the pictures, the text and the stat blocks out of it. It is one app for the Mac, the iPad and the iPhone. One library holds the logic, another everything on screen. Nothing it finds in a PDF is kept: it lives as long as the window shows that PDF, and leaves the app only when the user copies, drags or exports it. Pluck has no server, no account and no sync.

## Components

What is around the app. An arrow means "sends data to".

```mermaid
flowchart TB
    pdf["The user's PDF"] --> pluck["Pluck"]
    keeper["Scrollkeeper"] --> folder["Shared folder"]
    folder --> pluck
    pluck --> out["Copies, drags, files"]
    out --> others["Other apps"]
```

Inside the app:

| Library | What it holds |
| --- | --- |
| `PluckKit` | All the logic: finding, decoding, turning, exporting, and each window's state |
| `PluckUI` | Everything on screen, for all three devices |

| From outside | What Pluck uses it for |
| --- | --- |
| `PageFonts` | The real font of each piece of text on a page, and the shapes, pictures and lines drawn there |
| `PDFObjects` | Reading dictionaries and streams inside a PDF |
| `TablesideShared` | The bridge to Scrollkeeper, the toolkit's shared folder, and settings storage |
| `AppNotices` | The empty window's welcome, and the About screen on the iPad and iPhone |
| `libwebp` | Writing WebP, which Apple's ImageIO can't |
| PDFKit, Core Graphics | Apple's own PDF reading and drawing |

Scrollkeeper is a separate app that downloads the PDFs a user owns. Pluck works without it.

What Pluck shares with the other apps:

- **It takes** Scrollkeeper's library list, covers and downloaded PDFs. It only reads them.
- **It gives** stat blocks, as data that apps such as Turnkeeper can paste, and pictures as WebP, PNG and TIFF.

The agreements behind this are written down once for all the apps, in tabletop-kit's [COOPERATION.md](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md): [the shared folder](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#scrollkeepers-shared-folder), [Scrollkeeper's links](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#scrollkeepers-links), [the title list file](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#the-title-list-file) and [stat blocks](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#stat-blocks).

## Dependency graph

An arrow means "depends on".

```mermaid
flowchart TB
    mac["Pluck (Mac)"] --> ui["PluckUI"]
    ios["Pluck-iPad"] --> ui
    ui --> kit["PluckKit"]
    ui --> notices["AppNotices"]
    ui --> shared["TablesideShared"]
    kit --> shared
    kit --> objects["PDFObjects"]
    kit --> fonts["PageFonts"]
    fonts --> objects
    kit --> webp["libwebp"]
```

This command prints one line for each arrow, and three for `PluckKitTests`, which depends on `PluckKit`, `TablesideShared` and `libwebp`:

```sh
swift package dump-package | jq -r '.targets[] | .name as $t | .dependencies[]
  | "\($t) -> \((.byName // .product // .target)[0])"'
```

`Pluck-iPad`, for the iPad and the iPhone, isn't in its output: it is in `ios/Pluck.xcodeproj`. Nor is the arrow from `PageFonts` to `PDFObjects`, which is the kit's own. Both entry points only start `PluckApp`. The UI tests in `ios/UITests` import neither library: they drive the finished app.

### Inside PluckKit

`PluckKit` is one module, so the compiler doesn't guard the borders between its folders. An arrow means "uses types of". The point here is the one arrow that goes the wrong way:

```mermaid
flowchart TB
    model["Model"] --> text["Text"]
    model --> export["Export"]
    model --> pdf["PDF"]
    model --> imaging["Imaging"]
    text --> export
    text --> pdf
    export --> pdf
    export --> imaging
    pdf --> imaging
    pdf -.-> model
```

That is the dotted one: `PDFImageSource` makes `ExtractedImage`, which lives in `Model`. `Text` uses only one thing of `Export`, the `Pasteboard` protocol, and one thing of `PDF`, opening and unlocking the file. Two things are left out: `PluckError`, which most folders throw, and the folder `Scrollkeeper`, which holds only Pluck's settings for the kit's bridge.

## Subsystems

```mermaid
flowchart TB
    screens["The screens"] --> state["The window's state"]
    state --> pictures["Pictures"]
    state --> text["Text and stat blocks"]
```

An arrow means "calls". Each of the four has its own part below.

### Pictures

How a picture is found. An arrow means "hands its result to".

```mermaid
flowchart TB
    scanner["PDFPageScanner"] --> decoder["PDFImageDecoder"]
    scanner -- "Map Mode" --> map["PDFMapRenderer"]
    decoder --> source["PDFImageSource"]
    map --> source
    source --> library["ImageLibrary"]
```

How it leaves the app, with arrows of the same meaning:

```mermaid
flowchart TB
    request["RenderRequest"] --> exporter["ImageExporter"]
    request --> writer["PasteboardWriter"]
    exporter --> files["WebP files"]
    writer --> board["PNG and TIFF"]
```

| Part | Module | Responsible for | Not responsible for | Owns | Runs |
| --- | --- | --- | --- | --- | --- |
| `PDFImageSource`, with the scanner, decoder and map renderer | `PluckKit` | Finding the pictures a page paints, and decoding them | Which pictures are shown or selected | Its open PDF, and what each picture in it decoded to | On any thread, one call at a time behind a lock |
| `PDFPageThumbnailer` | `PluckKit` | Drawing small previews of pages | The pictures on them | Its own open PDF | The same, with its own lock |
| `ImageLibrary` | `PluckKit` | Each picture once, with the pages it is on | Full-size pixels | Thumbnails and page numbers | In the model, on the main actor |
| `Imaging` | `PluckKit` | Rotating, flipping, and encoding as WebP, PNG and TIFF | Where the pixels came from | Nothing | Anywhere |
| `Export` | `PluckKit` | File names, writing files, filling the pasteboard | Asking the user where to | Nothing | Anywhere; the pasteboard on the main actor |

- Two pictures are the same when their decoded pixels are. A border on 300 pages is one picture with 300 pages.
- Only thumbnails stay in memory. The full picture is decoded again, from its page and its place on that page, when it is copied, dragged, previewed or exported.
- With Map Mode off, a picture comes out at its own resolution and with its transparency. Map Mode is a setting that instead shows a picture as the page does, with what is painted over it. It has a scan and a library of its own, so neither mode changes the other's results.

Details: [the picture design](docs/specs/pdf-image-extractor/design.md).

### Text and stat blocks

A page's text goes through four stages. An arrow means "hands its result to", in all three diagrams.

```mermaid
flowchart TB
    read["Read: what stands where"] --> arrange["Arrange: in which order"]
    arrange --> build["Build: what it means"]
    build --> write["Write: Markdown, HTML, stat blocks"]
```

Reading and arranging:

```mermaid
flowchart TB
    fonts["PageFontReader (kit)"] --> reader["PageTextReader"]
    reader --> profile["DocumentProfile"]
    profile --> foot["FootLines"]
    foot --> finder["StatBlockFinder"]
    finder --> boxes["BoxFinder"]
    boxes --> columns["ColumnAnalyzer"]
```

| Step | What it adds |
| --- | --- |
| `PageFontReader` | The real fonts, and the shapes, pictures and lines on the page |
| `PageTextReader`, with `FormFieldReader` | The text in pieces, each with its place and font, and what is typed into a form |
| `DocumentProfile` | The body font of the whole PDF; drops running headers and page numbers |
| `FootLines` | Marks lines that stand apart at the foot of a page |
| `StatBlockFinder` | Claims the text of each stat block |
| `BoxFinder` | Sidebars and callouts |
| `ColumnAnalyzer` | The order to read the columns in |

Building and writing:

```mermaid
flowchart TB
    builder["ParagraphBuilder"] --> blocks["TextBlock"]
    parser["StatBlockParser"] --> builder
    blocks --> renderer["TextRenderer"]
    blocks --> export["StatBlockExport"]
```

| Part | Module | Responsible for | Not responsible for | Owns | Runs |
| --- | --- | --- | --- | --- | --- |
| `PDFTextSource` | `PluckKit` | Running these steps for one page at a time | Which pages are shown | Its open PDF, the document's profile and each finished page | On any thread, one call at a time behind a lock |
| `PageLayout` | `PluckKit` | The order: stat blocks, then boxes, then columns | What a line means | Nothing | Inside `PDFTextSource` |
| `TextBlock` | `PluckKit` | What the text is: heading, paragraph, box or stat block | Any output format | Nothing | Plain values, anywhere |
| `TextRenderer` | `PluckKit` | Plain text, Markdown and HTML | Finding structure | Nothing | Anywhere |
| `StatBlockExport` | `PluckKit` | The data other apps paste | Making a creature of it: the receiving app does that | The format's number | Anywhere; the pasteboard on the main actor |

The order matters. Stat blocks are claimed first, because the lines that divide their sections would otherwise look like the edges of a callout.

Details: [the text design](docs/specs/text-extraction/design.md).

### The window's state

Each window has one `PluckModel`. An arrow means "calls". Views also read the model directly, to show what is in it.

```mermaid
flowchart TB
    views["Views"] --> actions["AppActions"]
    actions --> model["PluckModel"]
    model --> source["PDFImageSource"]
    model --> thumbs["PDFPageThumbnailer"]
    model --> text["PDFTextSource"]
```

| Part | Module | Responsible for | Not responsible for | Owns | Runs |
| --- | --- | --- | --- | --- | --- |
| `PluckModel` | `PluckKit` | What one window shows, the selection, rotations, copying and exporting | Panels, sheets and alerts | The pictures and text found so far, and what the user did with them | Main actor; hands slow work to background tasks |
| `AppActions` | `PluckUI` | What a menu item or button does | Any state | Nothing | Main actor |
| `DocumentRouter`, Mac only | `PluckKit` | Handing each PDF the user opens to a window | Reading it | The PDFs still waiting | Main actor |
| `RecentDocuments` | `PluckKit` | The Open Recent list | Opening a PDF | The list's order | Main actor |

### The screens

Most views are shared. An arrow means "shows".

```mermaid
flowchart TB
    mac["DocumentWindow (Mac)"] --> detail["DocumentDetail"]
    pad["PadRootView (iPad)"] --> detail
    detail --> grid["ImageGrid"]
    detail --> text["Text or HTML view"]
    detail --> strip["StatBlockStrip"]
```

| Part | Module | Responsible for | Not responsible for | Owns | Runs |
| --- | --- | --- | --- | --- | --- |
| Shared views | `PluckUI` | The page list, the text, the stat blocks, settings, the Scrollkeeper list | What a command does | How they look, such as a search text | Main actor |
| `AppDelegate`, Mac only | `PluckUI` | Files and links that macOS hands to Pluck | Showing them | The router, the recent list and the Scrollkeeper bridge | Main actor |
| `PadPresenter`, iPad and iPhone | `PluckUI` | Which sheet or file browser is up | Doing the work behind it | Access to the open PDF, when iOS grants it only for a while | Main actor |
| `ImageDragWriter`, Mac only | `PluckUI` | Pictures dragged out | Which are selected | The drag in progress | Main thread; writes files on a queue of its own |

`AppActions`, `ImageGrid` and `PluckToolbar` exist once for each platform, under the same name and with the same functions where the shared views need them. Only one of each is compiled, so the shared views don't have to know which. On the Mac the grid is AppKit's, for selecting with a rubber band and dragging several files. The Mac asks with a panel at once. On the iPad, `AppActions` only notes in `PadPresenter` what to present, and the window presents it.

Details: [the iPad design](docs/specs/ipad-app/design.md).

## How data moves

### Opening a PDF

An arrow means "calls", and a dotted one "answers", in all of these.

```mermaid
sequenceDiagram
    participant Model as PluckModel
    participant Source as PDFImageSource
    Note over Model: the user opens a PDF
    Model->>Source: open and unlock
    loop each page, in the background
        Model->>Source: scan the page
        Source-->>Model: pictures, with thumbnails
        Note over Model: a picture seen before only gains a page
    end
```

Opening another PDF, or closing this one, raises a counter in the model. A scan that comes back with an older number is dropped, so a slow one can't put its pictures into the next PDF's window.

### Exporting pictures

The full-size pixels aren't kept, so an export reads the PDF again.

```mermaid
sequenceDiagram
    participant Model as PluckModel
    participant Exporter as ImageExporter
    participant Source as PDFImageSource
    Model->>Exporter: the pictures, as turned
    Exporter->>Source: decode at full size
    Source-->>Exporter: pixels
    Exporter-->>Model: WebP files written
```

### Opening a PDF from Scrollkeeper, on the Mac

First Pluck gets the list of titles:

```mermaid
sequenceDiagram
    participant Bridge as ScrollkeeperBridge
    participant Folder as Shared folder
    participant Keeper as Scrollkeeper
    Bridge->>Folder: read the list
    opt no list it can read
        Bridge->>Keeper: ask for the list
        Keeper-->>Bridge: a list file
    end
```

Then the user picks one that isn't downloaded yet. A title that is already in the shared folder opens at once.

```mermaid
sequenceDiagram
    participant Bridge as ScrollkeeperBridge
    participant Keeper as Scrollkeeper
    participant App as AppDelegate
    Bridge->>Keeper: ask for the title
    Keeper-->>App: progress, as links
    App->>Bridge: pass the progress on
    Keeper-->>App: the PDF
```

On the iPad and iPhone, Pluck reads only the shared folder. For a title that isn't there it opens Scrollkeeper, where the user downloads it.

## Rules that hold it together

- **`PluckKit` never imports SwiftUI.** AppKit and UIKit appear in it only for the pasteboard, fonts of form fields and item providers.
- **Logic goes into `PluckKit`, where it is unit tested.** `PluckUI` is kept thin and counts for no test coverage.
- **What touches the system comes in from outside**: the pasteboard, the settings and the recent-documents list each have a protocol, so tests can use one in memory.
- **A PDF is opened once for each job.** Pictures, thumbnails and text each open it for themselves, with a lock around it, so they can run at the same time.
- **Slow work leaves the main thread.** `PluckModel` stays on it, and hands out one page at a time.
- **The stat block format is a promise to other apps.** Its number goes up only for a change that an older reader can't ignore.
- **Pluck makes no network requests of its own.** On the Mac it still has the network permission, because the HTML view stays empty in the sandbox without it.

## What is stored where

| What | Where it lives | Who owns it | Who else reads it |
| --- | --- | --- | --- |
| Text format, Map Mode | Settings: `textFormat`, `mapMode` | `PluckModel` | Nobody |
| WebP quality and lossless | Settings: `exportQuality`, `exportLossless` | `WebPOptions`, set in `SettingsView` | Nobody |
| Obsidian callouts | Settings: `textObsidianCallouts` | `TextRenderOptions`, set in `SettingsView` | Nobody |
| Size of the thumbnails | Settings: `thumbnailSize` | The window's view | Nobody |
| Open Recent on the Mac | The system's list of recent documents | `SystemRecentDocuments` | The Dock |
| Open Recent on the iPad and iPhone | Settings: `recentDocumentBookmarks` | `BookmarkedRecentDocuments` | Nobody |
| Quick Look pictures, and on the iPad drags and text on its way out | Temporary folder: `Preview`, `Drags`, `Export` | `PluckModel`, `ImageDrag`, `AppActions` | The app that takes the drop |
| Copied stat blocks | Pasteboard: `io.github.scooper4711.pluck.statblock` | `StatBlockExport` | Turnkeeper and other apps |
| Scrollkeeper's list, covers and PDFs | The shared folder | Scrollkeeper | Pluck, reading only |
| A PDF's password | Memory only | `PluckModel` | Nobody |

Pluck keeps nothing in iCloud or the Keychain. The names of the settings and the pasteboard type are what a refactoring must not change.

## Loose ends

The code hasn't sprawled, so there is no plan here for where it should go. Three things are less tidy than the rest:

- **`PDF` and `Model` depend on each other**, through `ExtractedImage`. Moving that type out of `Model` would untie them.
- **Nothing checks that both platforms' `AppActions` match.** A function missing on one shows up only when that platform is built.
- **`StatBlockExport` sits in `Text`**, though it writes to the pasteboard like the types in `Export`.
