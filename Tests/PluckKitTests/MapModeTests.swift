import CoreGraphics
import Foundation
@testable import PluckKit
import TablesideShared
import Testing

/// A white 10×10 map placed at (50, 50), 100 points square, on a 200-point page, with a black
/// label rectangle painted over the given part of it.
private enum MapPage {
    static let leftHalf = "0 0 0 rg 50 50 50 100 re f"
    static let rightHalf = "0 0 0 rg 100 50 50 100 re f"

    @discardableResult
    static func add(to builder: PDFBuilder, map: Int, overlay: String) -> Int {
        builder.addPage(
            resources: "/XObject << /Map \(map) 0 R >>", content: "q 100 0 0 100 50 50 cm /Map Do Q \(overlay)")
        return map
    }

    static func addMap(to builder: PDFBuilder) -> Int {
        builder.addSolidImage(Color.white, width: 10, height: 10)
    }
}

private func placements(_ builder: PDFBuilder) throws -> [CGRect?] {
    let data = builder.build() as CFData
    let document = try #require(CGDataProvider(data: data).flatMap(CGPDFDocument.init))
    let page = try #require(document.page(at: 1))
    var found: [CGRect?] = []
    PDFPageScanner.scan(page) { found.append($0.placement) }
    return found
}

@Suite("Map Mode: where each image sits")
struct MapPlacementTests {
    @Test("An image covers the unit square under the current transformation")
    func plainPlacement() throws {
        let builder = PDFBuilder()
        MapPage.add(to: builder, map: MapPage.addMap(to: builder), overlay: "")

        #expect(try placements(builder) == [CGRect(x: 50, y: 50, width: 100, height: 100)])
    }

    @Test("q and Q save and restore the transformation")
    func nestedStates() throws {
        let builder = PDFBuilder()
        let image = builder.addSolidImage(Color.red)
        builder.addPage(
            resources: "/XObject << /Im \(image) 0 R >>",
            content: "q 2 0 0 2 0 0 cm q 10 0 0 10 5 5 cm /Im Do Q Q q 10 0 0 10 0 0 cm /Im Do Q")

        #expect(try placements(builder) == [
            CGRect(x: 10, y: 10, width: 20, height: 20), CGRect(x: 0, y: 0, width: 10, height: 10)
        ])
    }

    @Test("A form's matrix places its content, and its own Q can't undo the page's state")
    func formMatrix() throws {
        let builder = PDFBuilder()
        let image = builder.addSolidImage(Color.red)
        let form = builder.addStream(
            "/Type /XObject /Subtype /Form /BBox [0 0 100 100] /Matrix [1 0 0 1 20 30] "
                + "/Resources << /XObject << /Im \(image) 0 R >> >>",
            data: Data("Q Q 10 0 0 10 0 0 cm /Im Do".utf8))
        builder.addPage(
            resources: "/XObject << /Fm \(form) 0 R /Im \(image) 0 R >>",
            content: "q 1 0 0 1 5 5 cm /Fm Do 10 0 0 10 0 0 cm /Im Do Q")

        #expect(try placements(builder) == [
            CGRect(x: 25, y: 35, width: 10, height: 10), CGRect(x: 5, y: 5, width: 10, height: 10)
        ])
    }

    @Test("Images in tiling patterns have no known placement")
    func tilingPattern() throws {
        let builder = PDFBuilder()
        let image = builder.addSolidImage(Color.red)
        let pattern = builder.addStream(
            "/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 /BBox [0 0 10 10] /XStep 10 /YStep 10 "
                + "/Resources << /XObject << /Im \(image) 0 R >> >>",
            data: Data("q 10 0 0 10 0 0 cm /Im Do Q".utf8))
        builder.addPage(
            resources: "/Pattern << /P1 \(pattern) 0 R >>", content: "/Pattern cs /P1 scn 0 0 100 100 re f")

        #expect(try placements(builder) == [nil])
    }
}

@Suite("Map Mode: rendering the page over an image")
struct MapRenderingTests {
    @Test("Sizes keep the image's resolution, with at least 300 dpi and at most 8192 pixels a side")
    func pixelSizes() {
        let square = CGRect(x: 0, y: 0, width: 100, height: 100)
        let wide = CGRect(x: 0, y: 0, width: 200, height: 100)
        let size = { (rect: CGRect, width: Int, height: Int) in
            PDFMapRenderer.pixelSize(of: rect, imageWidth: width, imageHeight: height)
        }

        #expect(size(square, 1000, 1000) == CGSize(width: 1000, height: 1000))
        #expect(size(square, 10, 10) == CGSize(width: 417, height: 417))
        #expect(size(wide, 100_000, 50_000) == CGSize(width: 8192, height: 4096))
        #expect(size(.zero, 10, 10) == nil)
        #expect(PDFMapRenderer.thumbnailSize(of: wide, maximumDimension: 400) == CGSize(width: 400, height: 200))
        #expect(PDFMapRenderer.thumbnailSize(of: .zero, maximumDimension: 400) == nil)
    }

    @Test("In Map Mode the label painted over the map is in the picture; otherwise it isn't")
    func labelOverMap() throws {
        let builder = PDFBuilder()
        MapPage.add(to: builder, map: MapPage.addMap(to: builder), overlay: MapPage.leftHalf)
        let source = try PDFImageSource(url: builder.write())
        let locator = ImageLocator(pageIndex: 0, occurrenceIndex: 0)

        let plain = try source.loadImage(at: locator)
        let map = try source.loadImage(at: locator, inMapMode: true)

        #expect(plain.width == 10 && plain.pixel(0, 5) == Color.white + [255])
        #expect(map.width == 417 && map.height == 417)
        #expect(isClose(map.pixel(50, 200), Color.black + [255]))
        #expect(isClose(map.pixel(360, 200), Color.white + [255]))
    }

    @Test("An inline image is rendered at the size its abbreviated keys give")
    func inlineImage() throws {
        var content = Data("q 100 0 0 100 50 50 cm BI /W 2 /H 1 /CS /RGB /BPC 8 ID ".utf8)
        content.append(Data(Color.red + Color.blue))
        content.append(Data(" EI Q 0 0 0 rg 50 50 50 100 re f".utf8))
        let builder = PDFBuilder()
        builder.addPage(resources: "", content: content)
        let source = try PDFImageSource(url: builder.write())

        let map = try source.loadImage(at: ImageLocator(pageIndex: 0, occurrenceIndex: 0), inMapMode: true)

        #expect(map.width == 417 && isClose(map.pixel(50, 200), Color.black + [255]))
    }

    @Test("The size shown and the size exported come from the same place, even when the JPEG disagrees")
    func jpegLargerThanItsDictionary() throws {
        // The dictionary says 10×10, the JPEG holds 1000×1000, and the page shows it 2 points square.
        let builder = PDFBuilder()
        let image = builder.addImage(
            width: 10, height: 10, entries: "/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode",
            data: try Fixture.jpeg(color: Color.red, width: 1000, height: 1000))
        builder.addPage(resources: "/XObject << /Im \(image) 0 R >>", content: "q 2 0 0 2 50 50 cm /Im Do Q")
        let source = try PDFImageSource(url: builder.write())

        let scanned = try #require(source.scanPage(at: 0, inMapMode: true).images.first)
        let loaded = try source.loadImage(at: scanned.locator, inMapMode: true)

        #expect(scanned.isMapRendering)
        #expect(loaded.width == scanned.pixelWidth && loaded.height == scanned.pixelHeight)
    }

    @Test("An image without a known placement stays the plain image in Map Mode")
    func unplacedFallsBack() throws {
        let builder = PDFBuilder()
        let image = builder.addSolidImage(Color.red)
        let pattern = builder.addStream(
            "/Type /Pattern /PatternType 1 /PaintType 1 /TilingType 1 /BBox [0 0 10 10] /XStep 10 /YStep 10 "
                + "/Resources << /XObject << /Im \(image) 0 R >> >>",
            data: Data("q 10 0 0 10 0 0 cm /Im Do Q".utf8))
        builder.addPage(
            resources: "/Pattern << /P1 \(pattern) 0 R >>", content: "/Pattern cs /P1 scn 0 0 100 100 re f")
        let source = try PDFImageSource(url: builder.write())

        let scanned = try #require(source.scanPage(at: 0, inMapMode: true).images.first)
        let loaded = try source.loadImage(at: scanned.locator, inMapMode: true)

        #expect(!scanned.isMapRendering && scanned.pixelWidth == 4)
        #expect(loaded == (try source.loadImage(at: scanned.locator)))
    }
}

@MainActor
@Suite("Map Mode in the app")
struct MapModeModelTests {
    private let defaults = InMemorySettingsStorage()

    /// The same map on three pages: labeled on the left, on the right, and on the left again.
    private func openAtlas(_ model: PluckModel) async throws {
        let builder = PDFBuilder()
        let map = MapPage.addMap(to: builder)
        MapPage.add(to: builder, map: map, overlay: MapPage.leftHalf)
        MapPage.add(to: builder, map: map, overlay: MapPage.rightHalf)
        MapPage.add(to: builder, map: map, overlay: MapPage.leftHalf)
        await model.open(try builder.write(named: "Atlas"))
    }

    @Test("Off, pictures are found exactly as before: one map, its own pixels")
    func offIsUnchanged() async throws {
        let model = PluckModel(defaults: defaults)
        try await openAtlas(model)
        let image = try #require(model.visibleImages.first)

        #expect(model.visibleImages.count == 1 && !image.isMapRendering)
        #expect(image.pageIndexes == [0, 1, 2] && image.pixelWidth == 10)
        #expect(try model.renderRequest(for: image).render() == RasterImage(
            width: 10, height: 10, pixels: Data(Array(repeating: Color.white + [255], count: 100).flatMap { $0 })))
    }

    @Test("On, each different-looking placement is its own picture; identical ones merge")
    func onePerPlacement() async throws {
        let model = PluckModel(defaults: defaults)
        try await openAtlas(model)

        model.isMapMode = true
        while model.phase != .ready { await Task.yield() }

        #expect(model.visibleImages.map(\.pageIndexes) == [[0, 2], [1]])
        #expect(model.visibleImages.allSatisfy { $0.isMapRendering && $0.pixelWidth == 417 })
        let rendered = try model.renderRequest(for: model.visibleImages[1]).render()
        #expect(isClose(rendered.pixel(360, 200), Color.black + [255]))
    }

    @Test("Flipping clears the selection, shows the other library, and is remembered")
    func flipping() async throws {
        let model = PluckModel(defaults: defaults)
        try await openAtlas(model)
        model.selectedImageIDs = Set(model.visibleImages.map(\.id))

        model.isMapMode = true
        while model.phase != .ready { await Task.yield() }
        model.isMapMode = false

        #expect(model.selectedImageIDs.isEmpty && model.phase == .ready)
        #expect(model.visibleImages.count == 1 && model.scannedPageCount == 3)
        #expect(!PluckModel(defaults: defaults).isMapMode)
        model.isMapMode = true
        #expect(PluckModel(defaults: defaults).isMapMode)
    }

    @Test("Opening in Map Mode scans only Map Mode; the plain scan waits until it is shown")
    func openingInMapMode() async throws {
        defaults.set(true, forKey: PluckModel.mapModeDefaultsKey)
        let model = PluckModel(defaults: defaults)
        try await openAtlas(model)

        #expect(model.isMapMode && model.visibleImages.count == 2 && model.scans.plain == nil)

        model.isMapMode = false
        #expect(model.phase == .scanning)
        while model.phase != .ready { await Task.yield() }
        #expect(model.visibleImages.count == 1)
    }

    @Test("Toggling quickly starts Map Mode's scan once")
    func quickToggling() async throws {
        let model = PluckModel(defaults: defaults)
        try await openAtlas(model)

        model.isMapMode = true
        // Marked as started before its task runs, so the next flips find it and start no other.
        #expect(model.scans.map != nil)
        model.isMapMode = false
        model.isMapMode = true
        while model.phase != .ready { await Task.yield() }

        #expect(model.visibleImages.map(\.pageIndexes) == [[0, 2], [1]])
    }

    @Test("A Map Mode scan that starts after its PDF was closed leaves the empty window alone")
    func scanStartingAfterClose() async throws {
        let model = PluckModel(defaults: defaults)
        try await openAtlas(model)

        model.isMapMode = true
        model.close()
        // The scan's task runs only now, after the close it must not outlive.
        try await Task.sleep(for: .milliseconds(300))

        #expect(model.phase == .empty && model.scans.map == nil && model.visibleImages.isEmpty)
    }

    @Test("Flipping with no PDF open only remembers the choice")
    func flippingEmpty() {
        let model = PluckModel(defaults: defaults)
        model.isMapMode = true

        #expect(model.phase == .empty && defaults.bool(forKey: PluckModel.mapModeDefaultsKey))
    }
}
