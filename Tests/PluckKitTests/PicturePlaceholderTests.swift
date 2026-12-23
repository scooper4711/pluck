import CoreGraphics
import Foundation
import PDFKit
@testable import PluckKit
import Testing

@Suite("Text on pages with pictures", .serialized)
struct PicturePlaceholderTests {
    typealias Page = TextPage

    /// A heading with an icon before it, and a paragraph with one in the middle of a line and one between two lines.
    private static func page(hasPictures: Bool) -> Page {
        var page = Page()
        if hasPictures { page.picture(x: Page.leftColumn, top: 60, width: 14, height: 14) }
        page.line("Scarlet Triad Thug", x: Page.leftColumn + 16, top: 72, font: .display, size: 16)
        page.line("The thug waits beside the", x: Page.leftColumn, top: 100)
        if hasPictures { page.picture(x: Page.leftColumn + 151, top: 92, width: 5, height: 9) }
        page.line("old gate", x: Page.leftColumn + 157, top: 100)
        if hasPictures { page.picture(x: Page.leftColumn, top: 103, width: 6, height: 6) }
        page.line("and lets nobody through at night.", x: Page.leftColumn, top: 112)
        return page
    }

    @Test("Pictures leave no trace in the text")
    func picturesLeaveNoTrace() throws {
        let blocks = try Page.blocks(of: [Self.page(hasPictures: true), Self.page(hasPictures: false)])
        #expect(blocks[0] == blocks[1])
        #expect(!blocks[0].map(\.summary).joined().contains("\u{FFFC}"))
        #expect(blocks[1].count == 2)
    }

    /// The columns' lines are at different heights, so only the pictures show that they stand side by side.
    @Test("A picture's place still tells two columns apart")
    func picturesTellColumnsApart() throws {
        let blocks = try Page.blocks { page in
            page.lines(["The hut is hard to see, and made", "to be passed by."], x: Page.leftColumn, top: 100)
            page.picture(x: Page.leftColumn, top: 130, width: 200, height: 120)
            page.lines(["Its windows are barred with", "old iron."], x: Page.leftColumn, top: 270)
            page.picture(x: Page.rightColumn, top: 90, width: 200, height: 160)
            page.lines(["This hut was once used to keep", "the sick apart."], x: Page.rightColumn, top: 276)
        }
        #expect(blocks.map(\.summary) == [
            "p:The hut is hard to see, and made to be passed by.",
            "p:Its windows are barred with old iron.",
            "p:This hut was once used to keep the sick apart."
        ])
    }

    /// Without this, the test above would pass on a system whose PDFKit gives no placeholders.
    @Test("PDFKit puts a placeholder in the text for a picture", .enabled(if: isPlaceholderExpected))
    func pdfKitGivesPlaceholders() throws {
        let builder = PDFBuilder()
        Self.page(hasPictures: true).add(to: builder)
        let text = PDFDocument(data: builder.build())?.page(at: 0)?.string ?? ""
        #expect(text.contains("\u{FFFC}"))
    }

    private static var isPlaceholderExpected: Bool {
        if #available(macOS 27, *) { true } else { false }
    }
}
