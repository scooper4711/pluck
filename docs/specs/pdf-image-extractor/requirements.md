# Pluck — PDF image extractor: requirements

Pluck is a personal native macOS utility that opens a PDF and offers every
image inside it for copying, dragging out, or exporting as WebP.

## R1 Open a PDF
- R1.1 Open through File ▸ Open…, by dropping a PDF on the window, or via
  Finder's "Open With".
- R1.2 A password-protected PDF prompts for its password.
- R1.3 A file that is not a readable PDF reports an error instead of failing
  silently.
- R1.4 Several PDFs can be open at once, each in its own window, as in
  Preview. Opening a PDF that is already open brings its window forward.
- R1.5 File ▸ Open Recent lists recently opened PDFs and can be cleared.

## R2 Page navigator
- R2.1 The left-hand navigator lists every page of the PDF with a thumbnail.
- R2.2 Pages are multi-selectable.
- R2.5 Right-clicking an image offers "Show Page in Sidebar", which scrolls
  the navigator to the page the image is on and marks it briefly. The page
  selection is not changed. For an image on several pages, repeating the
  command steps through them.
- R2.4 Thumbnails fill the navigator's width, growing as it is widened, so a
  page can be read beside its extracted text.
- R2.3 With one page selected, the main view shows only the images on that
  page. With several pages selected it shows the images on those pages. With
  no page selected it shows every image in the document.

## R3 Image extraction
- R3.1 Images are extracted at their native pixel resolution, not re-rendered
  from the page.
- R3.2 Only images a page actually paints are attributed to it, including
  those painted through form XObjects, tiling patterns and inline images.
- R3.3 Transparency is honored: soft masks, stencil masks, color-key masks
  and stencil images all produce an alpha channel.
- R3.3a Colors match the page: CMYK images, JPEG-compressed ones included,
  follow the image's color space and `Decode` array, so none comes out as a
  negative.
- R3.4 An image that cannot be decoded is skipped and counted, never fatal.

## R4 Duplicate detection
- R4.1 Images whose decoded pixels are identical are shown once, however
  many pages or PDF objects they appear in (e.g. page-border decorations).
- R4.2 A de-duplicated image belongs to every page it appears on.
- R4.3 Only exact matches count. Images that merely look alike (re-encoded,
  resized or cropped copies) are different images and are all shown.

## R5 Selection and editing
- R5.1 Images are multi-selectable (click, ⌘/⇧-click, rubber band, ⌘A).
- R5.2 Selected images can be rotated left/right by 90° and flipped
  horizontally/vertically; edits compose and apply to copy, drag and export.

- R5.4 Space previews the selected images in Quick Look, as in Finder,
  rotated and flipped as shown, with arrows between them when several are
  selected; Space or Escape closes it.

## R6 Output
- R6.1 Copy puts the selected images on the pasteboard, alpha intact.
- R6.2 Dragging images out to Finder creates WebP files; other apps receive
  image data.
- R6.3 Export writes the selected (or all shown) images as WebP files into a
  chosen folder without overwriting existing files.
- R6.4 WebP export keeps the alpha channel; quality and lossless mode are
  configurable in Settings.

## R7 Packaging
- R7.1 Ships as a `.app` bundle with its own name and icon.
- R7.2 Automated tests cover the major workflows (open, page filter,
  de-duplication, transparency, edit, copy, export), with at least 80% line and
  region coverage of PluckKit.
- R7.3 When it opens, the app asks GitHub whether a newer version has been
  released, and says so only when there is one. A switch in Settings turns this
  off.
- R7.4 Pluck › Check for Updates… checks at any time and always reports the
  result. A newer version is downloaded to the Downloads folder only when the
  user agrees.
- R7.5 Pluck › About Pluck shows the notice Paizo's Community Use Policy
  prescribes, word for word with only the app's name filled in, the line
  "Pathfinder and Starfinder are registered trademarks and copyrights of Paizo
  Inc." and where to reach the author, then credits the libraries built into the
  app with their licenses: libwebp's copyright notice and BSD license in full.
- R7.6 The app runs in the App Sandbox, without a paid Apple developer account.
  It reads and writes only the files and folders the user opens, drops, saves
  to or exports into, plus the Downloads folder for updates. Its first
  sandboxed launch moves the settings an earlier version kept into the sandbox.

## R8 Open from Scrollkeeper
- R8.1 File › Open from Scrollkeeper… (⇧⌘O) lists the titles the user owns in
  Scrollkeeper that offer a PDF, and searches them by title, type and series
  as the user types; the best match is selected, so Return opens it.
- R8.2 The list comes from Scrollkeeper, which hands it to Pluck as a file
  (`scrollkeeper://index?app=pluck`), so it works in the App Sandbox (R7.6).
  Scrollkeeper starts in the background when it isn't running.
- R8.3 Opening a title asks Scrollkeeper (`scrollkeeper://open?sku=…&app=pluck`),
  which stays in the background, to download it when needed and open its PDFs
  in Pluck. Titles not yet downloaded are marked, and the button then says
  Download and Open.
- R8.3a While Scrollkeeper downloads the title, Pluck's window stays open and
  shows the progress on its row and in words, from the status links
  Scrollkeeper sends (`pluck://handoff?…`). The window closes when the PDFs
  are on their way; a failure shows Scrollkeeper's reason, in red.
- R8.4 The window says when Scrollkeeper isn't installed (with a link to get
  it), hasn't answered after 15 seconds (with buttons to open Scrollkeeper or
  try again), couldn't send the list (with its reason, such as needing to sign
  in), or handed over a list Pluck can't read or that is in a newer format.
- R8.5 When Scrollkeeper shares its library through the Tableside Toolkit's
  App Group (Scrollkeeper's app-handoff requirements 5 and 6), Pluck reads the
  titles from there at once, without asking Scrollkeeper, and shows each
  title's cover. It lists the titles with a PDF, or with an archive
  Scrollkeeper unpacks, as Scrollkeeper's own list for Pluck does. Without
  that, or when the shared list is in a format Pluck doesn't know, it asks as
  in R8.2.
- R8.6 A list read from the App Group follows Scrollkeeper's changes while the
  window is open, such as a download finishing.
- R8.7 A title already up to date in Scrollkeeper's shared download folder
  opens straight from there, without asking Scrollkeeper: its single PDF, or
  the PDFs of an unpacked archive. A title in a download folder the user chose
  in Scrollkeeper, which Pluck can't read, is still asked for (R8.3).

## R9 Map Mode
- R9.1 Map Mode (a toggle in the toolbar, View › Map Mode, ⌃⌘M, and the
  iPad's More menu) shows each picture as the page does: what the page
  paints over it, such as a map's labels, is part of the picture. It is
  remembered between launches.
- R9.2 With Map Mode off, extraction is exactly R3 and R4: nothing is
  re-rendered and no picture loses resolution.
- R9.3 A picture in Map Mode is the page rendered over the area the image
  covers, at the image's own resolution but at least 300 dpi, and at most
  8192 pixels a side.
- R9.4 In Map Mode each placement that looks different is its own picture
  (the same map with other labels on another page is another picture);
  placements that look the same are shown once.
- R9.5 An image whose placement isn't followed (inside a tiling pattern or an
  annotation) stays the plain image in Map Mode.
- R9.6 Switching mode shows the other set of pictures and clears the
  selection; a mode not yet scanned for the PDF is scanned then.
