import CoreGraphics
import Foundation
@testable import PluckKit

/// Builds a US Letter page of text for layout tests. Positions are given the way a reader sees
/// them: `top` is the distance of a line's baseline from the top of the page.
struct TextPage {
    enum Font: String, CaseIterable {
        case regular = "Courier"
        case bold = "Courier-Bold"
        case italic = "Courier-Oblique"
        /// A second typeface, for text that is set apart from the body.
        case display = "Helvetica-Bold"
        case sans = "Helvetica"

        var resourceName: String { "F\(Self.allCases.firstIndex(of: self)! + 1)" }
    }

    static let size = CGSize(width: 612, height: 792)
    static let leftColumn: CGFloat = 72
    static let rightColumn: CGFloat = 330
    static let leading: CGFloat = 12

    /// Stores the page turned: `/Rotate` in degrees, everything drawn so that it reads upright once a viewer turns it,
    /// and a corner that isn't at zero.
    var rotation = 0
    /// Draws as on a page that isn't turned, whatever `rotation` says: a viewer then shows the text sideways.
    var ignoresRotationWhenDrawing = false

    private var content = ""
    private var pictures = 0
    /// How much larger the page is than `size`, to the right and at the top.
    var growth = CGSize.zero
    /// Form fields as widget dictionaries, without the page reference.
    private var fields: [String] = []

    /// Draws text starting at `x`. Several `(text, font)` pieces continue on the same baseline.
    mutating func line(_ pieces: [(String, Font)], x: CGFloat, top: CGFloat, size: CGFloat = 10) {
        content += "BT 1 0 0 1 \(x) \(Self.size.height - top) Tm\n"
        for (text, font) in pieces {
            let escaped = text.replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "(", with: "\\(").replacingOccurrences(of: ")", with: "\\)")
            content += "/\(font.resourceName) \(size) Tf (\(escaped)) Tj\n"
        }
        content += "ET\n"
    }

    mutating func line(_ text: String, x: CGFloat, top: CGFloat, font: Font = .regular, size: CGFloat = 10) {
        line([(text, font)], x: x, top: top, size: size)
    }

    /// Draws consecutive lines and returns the `top` for whatever follows them.
    @discardableResult
    mutating func lines(_ texts: [String], x: CGFloat, top: CGFloat, font: Font = .regular) -> CGFloat {
        for (index, text) in texts.enumerated() {
            line(text, x: x, top: top + CGFloat(index) * Self.leading, font: font)
        }
        return top + CGFloat(texts.count) * Self.leading
    }

    /// Fills a gray panel whose top edge is `top` points down the page.
    mutating func panel(x: CGFloat, top: CGFloat, width: CGFloat, height: CGFloat) {
        content += "0.8 g \(x) \(Self.size.height - top - height) \(width) \(height) re f 0 g\n"
    }

    /// Paints a gray picture tagged as a figure, as InDesign does. For a tagged picture, and only for one, PDFKit puts
    /// a placeholder in the page's text.
    mutating func picture(x: CGFloat, top: CGFloat, width: CGFloat, height: CGFloat) {
        let matrix = "\(width) 0 0 \(height) \(x) \(Self.size.height - top - height)"
        content += "/Figure <</MCID \(pictures)>> BDC q \(matrix) cm /Picture Do Q EMC\n"
        pictures += 1
    }

    mutating func rule(x: CGFloat, top: CGFloat, width: CGFloat) {
        content += "\(x) \(Self.size.height - top) m \(x + width) \(Self.size.height - top) l S\n"
    }

    /// Adds a text field filled in with `value`, measuring `frame` from the top of the page.
    /// `entries` adds to or overrides the widget's dictionary: flags, alignment, appearance.
    mutating func field(_ value: String, in frame: CGRect, entries: String = "/DA (/Helv 10 Tf 0 g)") {
        let rect = CGRect(x: frame.minX, y: Self.size.height - frame.maxY, width: frame.width, height: frame.height)
            .applying(drawing)
        fields.append("""
            << /Type /Annot /Subtype /Widget /FT /Tx /F 4 /T (field\(fields.count)) /V (\(value)) \
            /Rect [\(rect.minX) \(rect.minY) \(rect.maxX) \(rect.maxY)] \(entries) >>
            """)
    }

    func add(to builder: PDFBuilder) {
        let fonts = Font.allCases
            .map { "/\($0.resourceName) << /Type /Font /Subtype /Type1 /BaseFont /\($0.rawValue) >>" }
            .joined(separator: " ")
        let picture = builder.addSolidImage([128, 128, 128])
        builder.addPage(
            resources: "/Font << \(fonts) >> /XObject << /Picture \(picture) 0 R >>",
            content: Data("\(drawingCommand)\(content)".utf8),
            options: PDFBuilder.PageOptions(
                mediaBox: mediaBox, rotation: rotation, annotations: fields.map(builder.addFormField)))
    }

    /// From the upright page to the page as it is stored.
    private var drawing: CGAffineTransform {
        let (width, height) = (Self.size.width, Self.size.height)
        return switch ignoresRotationWhenDrawing ? 0 : rotation {
        case 90: CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 30 + height, ty: 50)
        case 180: CGAffineTransform(a: -1, b: 0, c: 0, d: -1, tx: 30 + width, ty: 50 + height)
        case 270: CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: 30, ty: 50 + width)
        default: .identity
        }
    }

    private var drawingCommand: String {
        let matrix = drawing
        return "\(matrix.a) \(matrix.b) \(matrix.c) \(matrix.d) \(matrix.tx) \(matrix.ty) cm\n"
    }

    private var mediaBox: String {
        let size = CGSize(width: Self.size.width + growth.width, height: Self.size.height + growth.height)
        let box = CGRect(origin: .zero, size: size).applying(drawing)
        return "\(box.minX) \(box.minY) \(box.maxX) \(box.maxY)"
    }

    /// Builds a PDF from the pages and extracts each page's blocks.
    static func blocks(of pages: [TextPage]) throws -> [[TextBlock]] {
        let builder = PDFBuilder()
        pages.forEach { $0.add(to: builder) }
        let source = try PDFTextSource(url: builder.write())
        return (0..<source.pageCount).map(source.blocks)
    }

    static func blocks(_ build: (inout TextPage) -> Void) throws -> [TextBlock] {
        var page = TextPage()
        build(&page)
        return try blocks(of: [page])[0]
    }
}

extension TextBlock {
    /// A compact description for assertions: `h2:Title`, `p:Text`, `li:Text`, `sidebar[…]`.
    var summary: String {
        switch self {
        case .heading(let level, let runs): "h\(level):\(runs.map(\.text).joined())"
        case .paragraph(let runs): "p:\(runs.map(\.text).joined())"
        case .listItem(let runs): "li:\(runs.map(\.text).joined())"
        case .box(let box): "\(box.kind)[\(box.blocks.map(\.summary).joined(separator: " | "))]"
        case .statBlock(let block): "statblock:\(block.displayName)"
        }
    }
}
