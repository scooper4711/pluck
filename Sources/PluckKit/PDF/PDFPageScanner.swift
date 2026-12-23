import CoreGraphics
import Foundation
import PDFObjects

/// One painting of an image by a page's content.
struct PDFImageOccurrence {
    let stream: PDFStream
    /// Inline image data lives in the content stream and is only valid while it is being scanned.
    let isInline: Bool
    /// Looks up a resource (category, name) visible to the content that painted the image.
    let resource: (String, String) -> PDFObject?
    /// The area the image covers, in the page's default user space. `nil` when the image is
    /// painted by a tiling pattern or an annotation, whose placement this scanner doesn't follow.
    var placement: CGRect?
}

/// Finds the images a page actually paints by walking its content stream, descending into
/// form XObjects and tiling patterns, then the appearances of its annotations (a picture
/// placed in a form field). Images that merely sit in a shared resource dictionary are not
/// reported.
enum PDFPageScanner {
    /// Calls `visit` for each image in painting order. Occurrences must be consumed inside `visit`.
    static func scan(_ page: CGPDFPage, visit: @escaping (PDFImageOccurrence) -> Void) {
        let context = PDFScanContext(visit: visit)
        let contentStream = CGPDFContentStreamCreateWithPage(page)
        defer { CGPDFContentStreamRelease(contentStream) }
        context.scan(contentStream)
        for appearance in PDFAnnotationAppearances.visibleStreams(of: page) {
            context.scanContainer(appearance, parent: contentStream, kind: .unplaced)
        }
    }
}

private final class PDFScanContext {
    private static let maximumNesting = 12

    private let visit: (PDFImageOccurrence) -> Void
    private let operatorTable: CGPDFOperatorTableRef
    /// Forms and patterns already walked, so repeats and reference cycles are scanned once.
    private var scannedContainers: Set<PDFStream> = []
    /// The content streams being walked, outermost first.
    private var contentStreams: [CGPDFContentStreamRef] = []
    /// The current transformation matrix and those saved by `q`.
    private var transform = CGAffineTransform.identity
    private var savedTransforms: [CGAffineTransform] = []
    /// How many patterns or annotations enclose the content being walked.
    private var unplacedDepth = 0

    init(visit: @escaping (PDFImageOccurrence) -> Void) {
        self.visit = visit
        operatorTable = Self.makeOperatorTable()
    }

    deinit {
        CGPDFOperatorTableRelease(operatorTable)
    }

    func scan(_ contentStream: CGPDFContentStreamRef) {
        guard contentStreams.count < Self.maximumNesting else { return }
        contentStreams.append(contentStream)
        defer { contentStreams.removeLast() }
        let scanner = CGPDFScannerCreate(contentStream, operatorTable, Unmanaged.passUnretained(self).toOpaque())
        defer { CGPDFScannerRelease(scanner) }
        CGPDFScannerScan(scanner)
    }

    private static func makeOperatorTable() -> CGPDFOperatorTableRef {
        let table = CGPDFOperatorTableCreate()!
        CGPDFOperatorTableSetCallback(table, "Do") { scanner, info in
            PDFScanContext.from(info)?.paintXObject(scanner)
        }
        CGPDFOperatorTableSetCallback(table, "EI") { scanner, info in
            PDFScanContext.from(info)?.paintInlineImage(scanner)
        }
        CGPDFOperatorTableSetCallback(table, "q") { _, info in
            PDFScanContext.from(info)?.saveTransform()
        }
        CGPDFOperatorTableSetCallback(table, "Q") { _, info in
            PDFScanContext.from(info)?.restoreTransform()
        }
        CGPDFOperatorTableSetCallback(table, "cm") { scanner, info in
            PDFScanContext.from(info)?.concatenate(PDFOperands(scanner: scanner))
        }
        for setColor in ["scn", "SCN"] {
            CGPDFOperatorTableSetCallback(table, setColor) { scanner, info in
                PDFScanContext.from(info)?.selectPattern(scanner)
            }
        }
        return table
    }

    private static func from(_ info: UnsafeMutableRawPointer?) -> PDFScanContext? {
        info.map { Unmanaged<PDFScanContext>.fromOpaque($0).takeUnretainedValue() }
    }

    private func paintXObject(_ scanner: CGPDFScannerRef) {
        guard let stream = poppedResource(scanner, category: "XObject")?.stream else { return }
        switch stream.dictionary?.object("Subtype")?.name {
        case "Image":
            visit(PDFImageOccurrence(stream: stream, isInline: false, resource: resource, placement: placement))
        case "Form":
            scanContainer(stream, parent: CGPDFScannerGetContentStream(scanner), kind: .form)
        default:
            break
        }
    }

    private func paintInlineImage(_ scanner: CGPDFScannerRef) {
        var stream: CGPDFStreamRef?
        guard CGPDFScannerPopStream(scanner, &stream), let stream else { return }
        visit(PDFImageOccurrence(
            stream: PDFStream(ref: stream), isInline: true, resource: resource, placement: placement))
    }

    /// `scn` with a name operand selects a pattern; a tiling pattern has content of its own.
    private func selectPattern(_ scanner: CGPDFScannerRef) {
        guard let pattern = poppedResource(scanner, category: "Pattern")?.stream else { return }
        scanContainer(pattern, parent: CGPDFScannerGetContentStream(scanner), kind: .unplaced)
    }

    private func saveTransform() {
        savedTransforms.append(transform)
    }

    private func restoreTransform() {
        if let saved = savedTransforms.popLast() { transform = saved }
    }

    private func concatenate(_ operands: PDFOperands) {
        guard let matrix = operands.matrix() else { return }
        transform = matrix.concatenating(transform)
    }

    /// An image always fills the unit square of the current coordinate system.
    private var placement: CGRect? {
        guard unplacedDepth == 0 else { return nil }
        return CGRect(x: 0, y: 0, width: 1, height: 1).applying(transform)
    }

    private func poppedResource(_ scanner: CGPDFScannerRef, category: String) -> PDFObject? {
        var name: UnsafePointer<CChar>?
        guard CGPDFScannerPopName(scanner, &name), let name else { return nil }
        return resource(category, String(cString: name))
    }

    /// Resolves a resource from the innermost content stream outwards, because a form or pattern
    /// with no resources of its own uses those of whatever painted it.
    private func resource(_ category: String, _ name: String) -> PDFObject? {
        for contentStream in contentStreams.reversed() {
            if let object = CGPDFContentStreamGetResource(contentStream, category, name) {
                return PDFObject(ref: object)
            }
        }
        return nil
    }

    /// How a container's content is placed on the page.
    enum ContainerKind {
        /// A form XObject: its `/Matrix` maps its space into the painter's.
        case form
        /// A tiling pattern or an annotation appearance, whose placement isn't followed.
        case unplaced
    }

    func scanContainer(_ stream: PDFStream, parent: CGPDFContentStreamRef, kind: ContainerKind) {
        guard scannedContainers.insert(stream).inserted, let dictionary = stream.dictionary else { return }
        // A container's content runs in a graphics state of its own, whatever its `q` and `Q` do.
        let outer = (transform, savedTransforms, unplacedDepth)
        defer { (transform, savedTransforms, unplacedDepth) = outer }
        savedTransforms = []
        switch kind {
        case .form: transform = Self.formMatrix(of: dictionary).concatenating(transform)
        case .unplaced: unplacedDepth += 1
        }
        // Core Graphics needs some dictionary here; a container with no resources gets its own
        // dictionary, which has no resource categories, so `resource` falls back to the parent's.
        let resources = dictionary.object("Resources")?.dictionary ?? dictionary
        let contentStream = CGPDFContentStreamCreateWithStream(stream.ref, resources.ref, parent)
        defer { CGPDFContentStreamRelease(contentStream) }
        scan(contentStream)
    }

    private static func formMatrix(of dictionary: PDFDictionary) -> CGAffineTransform {
        let values = dictionary.object("Matrix")?.array?.numbers ?? []
        guard values.count == 6 else { return .identity }
        return CGAffineTransform(a: values[0], b: values[1], c: values[2], d: values[3], tx: values[4], ty: values[5])
    }
}
