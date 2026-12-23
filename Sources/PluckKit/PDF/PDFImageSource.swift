import CoreGraphics
import Foundation
import os
import PDFObjects

/// Where an image is painted: the n-th image occurrence on a page, in painting order.
public struct ImageLocator: Hashable, Sendable {
    public let pageIndex: Int
    public let occurrenceIndex: Int
}

/// What scanning one page found.
public struct PageScanResult: Sendable {
    public var images: [ExtractedImage] = []
    /// Images the page paints that could not be decoded.
    public var failureCount = 0
}

/// Extracts images from one PDF. Safe to call from any thread; calls are serialized.
public final class PDFImageSource: @unchecked Sendable {
    public static let thumbnailDimension = 400

    private static let logger = Logger(subsystem: "io.github.scooper4711.Pluck", category: "extraction")

    public let pageCount: Int

    private let document: CGPDFDocument
    private let lock = NSLock()
    /// What each image stream decoded to (`nil` when it failed), so an image repeated across
    /// pages is decoded once. Stream pointers stay valid for the life of `document`.
    private var scannedStreams: [PDFStream: ExtractedImage?] = [:]

    public init(url: URL, password: String = "") throws {
        document = try PDFDocumentOpener.open(url, password: password)
        pageCount = document.numberOfPages
    }

    /// Finds, decodes and summarizes every image painted by a page. In Map Mode each picture is
    /// summarized as the page shows it, with what is painted over it; see `PDFMapRenderer`.
    public func scanPage(at pageIndex: Int, inMapMode: Bool = false) -> PageScanResult {
        lock.withLock {
            var result = PageScanResult()
            var occurrenceIndex = 0
            scan(pageIndex) { page, occurrence in
                let locator = ImageLocator(pageIndex: pageIndex, occurrenceIndex: occurrenceIndex)
                occurrenceIndex += 1
                if let image = self.summary(of: occurrence, at: locator) {
                    result.images.append(
                        inMapMode ? Self.mapSummary(of: image, on: page, at: occurrence, locator: locator) : image)
                } else {
                    result.failureCount += 1
                }
            }
            return result
        }
    }

    /// Decodes the full-resolution pixels of a previously scanned image; in Map Mode, renders
    /// them as the page shows them.
    public func loadImage(at locator: ImageLocator, inMapMode: Bool = false) throws -> RasterImage {
        try lock.withLock {
            var occurrenceIndex = 0
            var outcome: Result<RasterImage, Error>?
            scan(locator.pageIndex) { page, occurrence in
                if occurrenceIndex == locator.occurrenceIndex {
                    outcome = inMapMode
                        ? Self.mapRendering(on: page, at: occurrence) : Self.decodeResult(of: occurrence)
                }
                occurrenceIndex += 1
            }
            guard let outcome else {
                throw PluckError.imageNotFound(page: locator.pageIndex, occurrence: locator.occurrenceIndex)
            }
            return try outcome.get()
        }
    }

    private func scan(_ pageIndex: Int, visit: @escaping (CGPDFPage, PDFImageOccurrence) -> Void) {
        guard let page = document.page(at: pageIndex + 1) else { return }
        autoreleasepool { PDFPageScanner.scan(page) { visit(page, $0) } }
    }

    private func summary(of occurrence: PDFImageOccurrence, at locator: ImageLocator) -> ExtractedImage? {
        if !occurrence.isInline, let known = scannedStreams[occurrence.stream] { return known }
        let image = Self.summarize(occurrence, at: locator)
        if !occurrence.isInline { scannedStreams[occurrence.stream] = .some(image) }
        return image
    }

    private static func summarize(_ occurrence: PDFImageOccurrence, at locator: ImageLocator) -> ExtractedImage? {
        do {
            let raster = try decode(occurrence)
            return ExtractedImage(
                id: raster.contentHash, pixelWidth: raster.width, pixelHeight: raster.height,
                thumbnail: try raster.makeThumbnail(maximumDimension: thumbnailDimension), locator: locator)
        } catch {
            logger.info("Skipped an image on page \(locator.pageIndex + 1): \(error.localizedDescription)")
            return nil
        }
    }

    private static func decodeResult(of occurrence: PDFImageOccurrence) -> Result<RasterImage, Error> {
        do {
            return .success(try decode(occurrence))
        } catch {
            return .failure(error)
        }
    }

    private static func decode(_ occurrence: PDFImageOccurrence) throws -> RasterImage {
        let parser = PDFColorSpaceParser { occurrence.resource("ColorSpace", $0) }
        return try PDFImageDecoder(colorSpaceParser: parser).decode(occurrence.stream)
    }
}

// MARK: - Map Mode

extension PDFImageSource {
    /// The picture as the page shows it, as its own picture: identified by the image and how its
    /// placement looks, so the same map with other labels elsewhere is another picture. Falls back
    /// to the plain image when its placement isn't known or can't be drawn. `image` may be the
    /// summary of an earlier painting of the same stream, so the locator is this painting's.
    private static func mapSummary(
        of image: ExtractedImage, on page: CGPDFPage, at occurrence: PDFImageOccurrence, locator: ImageLocator
    ) -> ExtractedImage {
        guard let placement = occurrence.placement,
              let size = mapPixelSize(of: occurrence, placement: placement),
              let thumbnailSize = PDFMapRenderer.thumbnailSize(of: placement, maximumDimension: thumbnailDimension),
              let thumbnail = try? PDFMapRenderer.render(page, placement: placement, size: thumbnailSize),
              let thumbnailImage = try? thumbnail.makeCGImage()
        else { return image }
        return ExtractedImage(
            id: "\(image.id)-\(thumbnail.contentHash)", pixelWidth: Int(size.width), pixelHeight: Int(size.height),
            thumbnail: thumbnailImage, locator: locator, isMapRendering: true)
    }

    private static func mapRendering(
        on page: CGPDFPage, at occurrence: PDFImageOccurrence
    ) -> Result<RasterImage, Error> {
        guard let placement = occurrence.placement, let size = mapPixelSize(of: occurrence, placement: placement)
        else { return decodeResult(of: occurrence) }
        return Result { try PDFMapRenderer.render(page, placement: placement, size: size) }
    }

    /// The size of a Map Mode picture, for the grid and the export alike. The image's resolution comes from its
    /// dictionary (inline images abbreviate the keys), so the picture isn't decoded only to be drawn again by the
    /// page. The dictionary wins even when a JPEG holds more pixels than it says, so both agree.
    private static func mapPixelSize(of occurrence: PDFImageOccurrence, placement: CGRect) -> CGSize? {
        guard let info = try? PDFImageInfo(stream: occurrence.stream) else { return nil }
        return PDFMapRenderer.pixelSize(of: placement, imageWidth: info.width, imageHeight: info.height)
    }
}
