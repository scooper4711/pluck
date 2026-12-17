import Foundation

/// The images of one PDF, found a page at a time, plainly or in Map Mode.
struct LibraryScan {
    var library = ImageLibrary()
    var scannedPageCount = 0
    var isComplete = false
}

/// The plain scan and the Map Mode one. Opening a PDF scans it in the mode shown; the other mode
/// is scanned the first time it is shown. Each is `nil` until its scan starts.
struct LibraryScans {
    var plain: LibraryScan?
    var map: LibraryScan?

    subscript(inMapMode inMapMode: Bool) -> LibraryScan? {
        get { inMapMode ? map : plain }
        set { if inMapMode { map = newValue } else { plain = newValue } }
    }
}

extension PluckModel {
    /// The images of the mode shown: plain, or as the page shows them in Map Mode.
    public var library: ImageLibrary {
        scans[inMapMode: isMapMode]?.library ?? ImageLibrary()
    }

    /// How many pages the shown mode's scan has been through.
    public var scannedPageCount: Int {
        scans[inMapMode: isMapMode]?.scannedPageCount ?? 0
    }

    /// Remembers the choice, and shows the other library: its images have other ids, so the
    /// selection goes. A mode not yet scanned for this PDF is scanned now.
    func mapModeChanged() {
        defaults.set(isMapMode, forKey: Self.mapModeDefaultsKey)
        selectedImageIDs = []
        guard let source, phase == .ready || phase == .scanning else { return }
        let shown = scans[inMapMode: isMapMode]
        phase = shown?.isComplete == true ? .ready : .scanning
        guard shown == nil else { return }
        let inMapMode = isMapMode
        // Read now, not when the task runs: a task that starts after the PDF was closed or replaced must
        // find itself superseded.
        let scanGeneration = generation
        // Marked as started now, not when the task runs, so quick toggling can't start a second scan.
        scans[inMapMode: inMapMode] = LibraryScan()
        Task { await scanPages(of: source, generation: scanGeneration, inMapMode: inMapMode) }
    }

    /// Scans every page of `source` into the library of one mode. Returns when done or superseded.
    func scanPages(of source: PDFImageSource, generation scanGeneration: Int, inMapMode: Bool) async {
        guard scanGeneration == generation else { return }
        if scans[inMapMode: inMapMode] == nil { scans[inMapMode: inMapMode] = LibraryScan() }
        for pageIndex in 0..<source.pageCount {
            let result = await Task.detached { source.scanPage(at: pageIndex, inMapMode: inMapMode) }.value
            guard scanGeneration == generation else { return }
            scans[inMapMode: inMapMode]?.library.add(result, pageIndex: pageIndex)
            scans[inMapMode: inMapMode]?.scannedPageCount = pageIndex + 1
        }
        scans[inMapMode: inMapMode]?.isComplete = true
        if inMapMode == isMapMode { phase = .ready }
    }
}
