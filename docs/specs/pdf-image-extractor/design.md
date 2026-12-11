# Pluck — design

## Shape

A Swift package with four targets (the iPad app built from them is in the `ipad-app` spec):

| Target | Role |
| --- | --- |
| `PluckKit` | All logic: PDF scanning, image decoding, de-duplication, edits, WebP/PNG encoding, export, pasteboard, and the observable `PluckModel`. |
| `PluckUI` | Thin SwiftUI/AppKit shell: split view, page sidebar, image grid, menus, panels. |
| `Pluck` | The Mac entry point, which starts `PluckUI`'s app. |
| `PluckKitTests` | Swift Testing suite driving `PluckKit` against PDFs it writes by hand. |

`scripts/build-app.sh` builds the release binary and assembles `build/Pluck.app`, signed with
`Resources/Pluck.entitlements` (R7.6): the App Sandbox, network client (GitHub's update check, and WebKit, whose web
content process won't start without it), read-write access to files the user picks, the Downloads folder for
updates, and the Tableside Toolkit's App Group (`TEAM_ID.io.github.scooper4711.tableside`, R8.5), into which the
script puts the team of the Developer ID certificate (or `TEAM_ID`), leaving it out of an ad hoc build. `Resources/container-migration.plist` goes into the bundle; on the first sandboxed launch macOS moves the
preferences into the container.

`scripts/sign-app.sh` signs the app with the first Developer ID Application certificate in the keychain, with the
hardened runtime and a secure timestamp, or ad hoc when there is none (`SIGNING_IDENTITY` overrides it). On GitHub,
`scripts/add-signing-certificate.sh` puts the certificate from the `DEVELOPER_ID_CERTIFICATE` and
`DEVELOPER_ID_CERTIFICATE_PASSWORD` secrets into a temporary keychain; without it a release fails and a trial build
is signed ad hoc. For a release, `scripts/notarize.sh` signs the disk image, has Apple's notary service check it
(the `NOTARY_APPLE_ID`, `NOTARY_TEAM_ID` and `NOTARY_PASSWORD` secrets, or a notarytool keychain profile on a Mac)
and staples the ticket to it. The team ID is kept only in the secrets and the keychain.

## Extraction pipeline

1. **Scan** (`PDFPageScanner`) — walk a page's content stream with
   `CGPDFScanner`, reporting each image actually painted: `Do` on image
   XObjects, recursion into form XObjects and tiling patterns (`scn`/`SCN`),
   and inline images (`EI`). Walking painted content rather than the resource
   dictionary matters because many PDFs share one resource dictionary across
   every page.
2. **Decode** (`PDFImageDecoder`) — turn an image stream into a
   `RasterImage` (8-bit sRGB, straight alpha). JPEG/JPEG 2000 streams go
   through ImageIO. ImageIO reads a four-color (CMYK) JPEG as Photoshop writes
   it, flipping samples an Adobe marker says are inverted; in a PDF the samples
   mean what they say unless the image's `Decode` array inverts them, so such
   images are rebuilt from ImageIO's samples in the PDF's color space with that
   `Decode` array (otherwise they come out as negatives). Raw samples are wrapped in a `CGImage` using the parsed
   color space (`PDFColorSpaceParser`), bit depth and `Decode` array. The
   alpha channel comes from `SMask`, a stencil `Mask` stream, a color-key
   `Mask` array, or the image being a stencil itself.
3. **De-duplicate** (`ImageLibrary`) — the image identity is the SHA-256 of
   its decoded pixels. The library keeps one `ExtractedImage` per identity and
   records every page it appears on. `PDFImageSource` also remembers which
   stream produced which identity, so a border repeated on 300 pages is only
   decoded once.

Only a thumbnail of each image stays in memory. Full-resolution pixels are
re-decoded on demand from an `ImageLocator` (page index + occurrence index).

### Map Mode

`PDFPageScanner` follows the transformation matrix (`q`, `Q`, `cm`, a form's
`/Matrix`; a form's own `Q` can't reach the page's saved states) and gives
each occurrence its `placement`, the unit square under the matrix. Images in
tiling patterns and annotation appearances get none. `PDFMapRenderer` draws
the page (Core Graphics, so annotations are not drawn) into that rectangle.
`scanPage(at:inMapMode:)` renders a 400-pixel version for the thumbnail and
the identity (`<image hash>-<rendering hash>`), and marks the image
`isMapRendering`, which `RenderRequest` passes to `loadImage(at:inMapMode:)`.
The model keeps one `LibraryScan` per mode and scans a mode when it is first
shown. With Map Mode off the scanner still follows the matrix, which is only
arithmetic beside the walk: the images found, their order, ids and pixels are
those of R3 and R4, and nothing is rendered.

## Editing

`ImageTransform` models the eight orientations as "mirror, then N clockwise
quarter turns". `applying(_:)` composes a new `ImageEdit` on top. The transform
is applied to thumbnails for display and to full-size pixels on output.

## Output

- `WebPEncoder` wraps libwebp (statically linked through SwiftPM); ImageIO
  cannot write WebP.
- `ImageExporter` renders a `RenderRequest` and writes a uniquely named
  `.webp`; used by both Export and drag-out file promises.
- `PasteboardWriter` puts PNG + TIFF per image on the pasteboard, because
  few apps accept WebP pasted.
- A drag carries a WebP file promise per image (`NSFilePromiseProvider`) plus
  PNG data for apps that take pictures rather than files, such as Flip Map
  Printer. The PNG is attached to the drag's pasteboard items through an
  `NSPasteboardItemDataProvider` once the drag begins, and rendered only if a
  drop asks for it. Adding the type by subclassing the promise provider does
  not work: the type is advertised but the data is never requested.

## Concurrency

`PDFImageSource` and `PDFPageThumbnailer` each own a private `CGPDFDocument`
guarded by a lock, so they can be called synchronously from drag callbacks and
from detached tasks. `PluckModel` is `@MainActor` and scans one page per
detached task so the UI fills in progressively.

## Windows

`WindowGroup(for: URL.self)` gives one window per PDF, each with its own
`PluckModel`; SwiftUI brings the existing window forward when a URL is opened
twice. Every open request (File ▸ Open, Open Recent, Finder, a drop) goes
through `DocumentRouter`: whichever window sees the pending URLs first opens a
window for each. The empty window shown at launch closes as soon as any
document window exists. File-open events are taken from the app delegate, not
SwiftUI's `onOpenURL`, which loses files when several arrive together.

`RecentDocuments` backs File ▸ Open Recent with the system recent-documents
list (so the Dock menu shows them too) but keeps its own ordered copy, because
the system list updates late.

## UI

`NavigationSplitView`: a SwiftUI `List` of pages (multi-select) and an
`NSCollectionView` grid. The grid is AppKit because it provides rubber-band
selection and multi-item drag with file promises.

## Updates

`PluckKit/Updates`: `AppUpdater` asks GitHub's `releases/latest` for the
repository, compares the tag with the bundle version (`AppVersion`, number by
number) and offers the release's `.dmg`. A 404, which GitHub answers before the
first release, counts as up to date. Builds without a version (0.0.0) skip the
launch check, which would otherwise always find an update. The app shows results
in app-modal alerts (`UpdateAlerts`), so they appear once however many windows
are open; the launch check follows the user default `checksForUpdatesAtLaunch`,
on unless turned off in Settings.

## Preview

`ImageCollectionView.keyDown` hands Space to the window, which renders the
selection with `PluckModel.previewSelection()` (the same `RenderRequest` as Copy)
to PNGs in a new temporary folder and shows them with SwiftUI's
`quickLookPreview`.

## Open from Scrollkeeper

`ScrollkeeperBridge`, from tabletop-kit's `TablesideShared` (its
`docs/specs/tableside-shared`, R5), holds the window's state; Mapsmith uses the
same bridge. Pluck configures it with `ScrollkeeperBridgeConfiguration.pluck`
(PluckKit): the key and status scheme `pluck`, the library titles that may hold
a PDF (a PDF edition or an archive Scrollkeeper unpacks), PDFs only, and one
request at a time. `AppDelegate` makes it with the kit's `WorkspaceLauncher`,
which wraps `NSWorkspace`, and `ToolkitGroup.scrollkeeperFolder()`.

`requestIndex()` opens `scrollkeeper://index?app=pluck` in the background.
Scrollkeeper writes the list and opens it with Pluck; `AppDelegate` passes files
with the `scrollkeeperindex` extension to `receive(_:)` and the rest to the
document router. `Info.plist` imports the file's type,
`io.github.scooper4711.scrollkeeper.index`, and lists it as a document type, so
Launch Services can open it with Pluck. `open(_:)` asks in the background and
records a `ScrollkeeperRequest`; `Info.plist` registers the `pluck` URL scheme,
and the status links (`isStatusLink`) go to `receiveStatus(_:)`, which moves the
request through requested, downloading, done or failed, or marks a failed list
request (empty SKU). `ScrollkeeperWindow` is a separate `Window` scene; it shows
the one request the bridge holds and closes when that request is done.

With the App Group (R8.5–R8.7) the bridge first reads Scrollkeeper's
`library.json`; a missing, unreadable or newer list falls back to the index
request. Each entry gets its `coverURL` and, when the download folder is the
shared one, `localFiles`; neither is decoded from the handed-over index.
`open(_:)` hands `localFiles` to `openDocuments`, which `AppDelegate` points at
the document router, instead of sending a request. `AppDelegate` keeps a
`LibraryChangeObserver` that calls `refreshLibrary()`, which reads the list
again only while the list shown came from it. Each row shows the cover
(the kit's `ScrollkeeperCoverThumbnail`, read off the main thread).

## Known limits

- Separation/DeviceN color spaces are approximated (tint functions are not
  evaluated).
- Soft-mask `Matte` pre-blending is not undone.
- Images inside Type 3 fonts and annotations are not reported.
