import CoreGraphics
import Foundation
@testable import PluckKit
import Testing

/// One at a time: PDFKit can wait forever for the system's font service when many tests ask it for text at once.
@Suite("Reading pages that are stored turned", .serialized)
struct TurnedPageTests {
    typealias Page = TextPage

    /// Two columns with bold text, a sidebar on a panel, a callout between rules and a filled-in form field.
    private static func blocks(rotation: Int, isShownSideways: Bool = false) throws -> [TextBlock] {
        try Page.blocks { page in
            page.rotation = rotation
            page.ignoresRotationWhenDrawing = isShownSideways
            page.line("Vault Of The Lantern", x: Page.leftColumn, top: 72, font: .display, size: 24)
            page.line([("Treasure:", .bold), (" a vial of ", .regular), ("holy water", .italic), (" lies", .regular)],
                      x: Page.leftColumn, top: 110)
            page.lines(["beneath the loose stone in the wall.", "Nobody has looked there for years."],
                       x: Page.leftColumn, top: 122)
            page.rule(x: Page.leftColumn, top: 190, width: 220)
            page.lines(["The door is locked, and the key is", "in the possession of the warden."],
                       x: Page.leftColumn, top: 206, font: .sans)
            page.rule(x: Page.leftColumn, top: 226, width: 220)
            page.panel(x: Page.rightColumn - 8, top: 100, width: 226, height: 60)
            page.lines(["A sidebar about lanterns and the", "people who keep them burning at", "night in the harbor."],
                       x: Page.rightColumn, top: 118)
            page.line("Character Name", x: Page.rightColumn, top: 300)
            page.field("Eagan Norr", in: CGRect(x: Page.rightColumn, y: 304, width: 200, height: 18))
        }
    }

    @Test("A turned page reads as the upright one does", arguments: [90, 180, 270])
    func turnedPage(rotation: Int) throws {
        #expect(try Self.blocks(rotation: rotation) == Self.blocks(rotation: 0))
    }

    /// Some sheets have a `/Rotate` while their text is level only in the page's own coordinates.
    @Test("A page whose text a viewer shows sideways reads as it does without the turn", arguments: [90, 180, 270])
    func pageShownSideways(rotation: Int) throws {
        #expect(try Self.blocks(rotation: rotation, isShownSideways: true) == Self.blocks(rotation: 0))
    }

    @Test("The page they are compared with holds a heading, bold text, a callout, a sidebar and a field's value")
    func uprightPage() throws {
        let blocks = try Self.blocks(rotation: 0)
        let text = blocks.map(\.summary).joined(separator: "\n")
        #expect(text.contains("h1:Vault Of The Lantern") && text.contains("Character Name Eagan Norr"))
        #expect(text.contains("sidebar[p:A sidebar about lanterns") && text.contains("callout[p:The door is locked"))
        #expect(blocks.contains { block in
            guard case .paragraph(let runs) = block else { return false }
            return runs.first == TextRun("Treasure:", isBold: true)
        })
    }
}
