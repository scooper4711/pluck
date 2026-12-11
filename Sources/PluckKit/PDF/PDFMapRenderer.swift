import CoreGraphics
import Foundation

/// Renders the part of a page that an image covers, with whatever the page paints over it,
/// such as the labels on a map. Used only in Map Mode; otherwise images are decoded untouched.
enum PDFMapRenderer {
    /// Text drawn over a low-resolution picture still comes out at 300 dpi.
    static let minimumScale: CGFloat = 300 / 72
    /// The longest side of a full rendering, in pixels.
    static let maximumDimension: CGFloat = 8192

    /// The size to render a placement at: the image's own resolution, at least 300 dpi, and no
    /// side longer than `maximumDimension`. `nil` for a placement with no area.
    static func pixelSize(of placement: CGRect, imageWidth: Int, imageHeight: Int) -> CGSize? {
        guard placement.width > 0, placement.height > 0 else { return nil }
        let native = max(CGFloat(imageWidth) / placement.width, CGFloat(imageHeight) / placement.height)
        let capped = maximumDimension / max(placement.width, placement.height)
        return size(of: placement, scale: min(max(native, minimumScale), capped))
    }

    /// The size to render a placement at for a thumbnail whose longest side is `maximumDimension`.
    static func thumbnailSize(of placement: CGRect, maximumDimension: Int) -> CGSize? {
        guard placement.width > 0, placement.height > 0 else { return nil }
        return size(of: placement, scale: CGFloat(maximumDimension) / max(placement.width, placement.height))
    }

    /// Draws `placement`, in the page's default user space, onto a transparent canvas of `size` pixels.
    static func render(_ page: CGPDFPage, placement: CGRect, size: CGSize) throws -> RasterImage {
        guard let context = CGContext.rgba(width: Int(size.width), height: Int(size.height), data: nil) else {
            throw PluckError.renderingFailed(operation: "creating a canvas for a map")
        }
        context.interpolationQuality = .high
        context.scaleBy(x: size.width / placement.width, y: size.height / placement.height)
        context.translateBy(x: -placement.minX, y: -placement.minY)
        context.drawPDFPage(page)
        guard let image = context.makeImage() else {
            throw PluckError.renderingFailed(operation: "drawing a map")
        }
        return try RasterImage(cgImage: image)
    }

    private static func size(of placement: CGRect, scale: CGFloat) -> CGSize {
        CGSize(width: max(1, (placement.width * scale).rounded()), height: max(1, (placement.height * scale).rounded()))
    }
}
