import Foundation
@testable import PluckKit
import Testing

/// Lines at the foot of a page in a PDF of one page, where nothing repeats. The margin starts at 713 from the top.
@Suite("Lines at the foot of a page")
struct FootLinesTests {
    private typealias Page = TextPage
    private static let footer = "Example Footer Line"

    /// Two columns, the left one ending in the middle of a sentence at `lastTop`, and what `finish` adds.
    private func summaries(lastTop: CGFloat, _ finish: (inout Page) -> Void) throws -> [String] {
        try Page.blocks { page in
            let top = lastTop - Page.leading
            page.lines(["The left column has text", "that goes on in the"], x: Page.leftColumn, top: top)
            page.lines(["right column, where it", "comes to an end."], x: Page.rightColumn, top: top)
            finish(&page)
        }.map(\.summary)
    }

    @Test("A footer is a paragraph of its own, and the text above it still goes on in the next column",
          arguments: [Page.leftColumn, 150])
    func apart(x: CGFloat) throws {
        let summaries = try summaries(lastTop: 700) { $0.line(Self.footer, x: x, top: 770) }
        #expect(summaries == [
            "p:The left column has text that goes on in the right column, where it comes to an end.", "p:\(Self.footer)"
        ])
    }

    /// Under a picture, for example. Another type is a footer, or a picture's caption.
    @Test("A paragraph that starts at the foot of a column goes on in the next, if the type is the same", arguments: [
        (font: Page.Font.regular, last: "p:A paragraph starts here and goes on in the next column."),
        (font: .sans, last: "p:and goes on in the next column.")
    ])
    private func startsAtFoot(font: Page.Font, last: String) throws {
        let blocks = try Page.blocks { page in
            page.lines(["The left column has text", "that ends here."], x: Page.leftColumn, top: 686)
            page.line("A paragraph starts here", x: Page.leftColumn, top: 770, font: font)
            page.lines(["and goes on in", "the next column."], x: Page.rightColumn, top: 686)
        }
        #expect(blocks.last?.summary == last)
        #expect(blocks.first?.summary == "p:The left column has text that ends here.")
    }

    @Test("A paragraph at the foot of a column goes on before unfinished text above it in another type")
    func startsBelowOtherType() throws {
        let blocks = try Page.blocks { page in
            page.lines(["A list of things", "without an end"], x: Page.leftColumn, top: 686, font: .sans)
            page.line("A paragraph starts here", x: Page.leftColumn, top: 770)
            page.lines(["and goes on in", "the next column."], x: Page.rightColumn, top: 686)
        }
        #expect(blocks.map(\.summary) == [
            "p:A list of things without an end", "p:A paragraph starts here and goes on in the next column."
        ])
    }

    @Test("A date that hangs beside the last lines of a list doesn't stand apart")
    func hangingDate() {
        func line(_ text: String, x: CGFloat, width: CGFloat, top: CGFloat) -> TextFragment {
            let style = CharacterStyle(fontName: "Body", size: 10, isBold: false, isItalic: false)
            let frame = CGRect(x: x, y: top, width: width, height: 10)
            return TextFragment(frame: frame, characters: text.map { StyledCharacter(text: String($0), style: style) })
        }
        let list = [
            line("Once", x: 70, width: 21, top: 678), line("Something was", x: 100, width: 100, top: 678),
            line("said by someone", x: 100, width: 100, top: 690),
            line("about it.", x: 100, width: 50, top: 702), line("Then", x: 70, width: 21, top: 714),
            line("The right of someone", x: 100, width: 100, top: 714)
        ]
        let marked = FootLines(pageSize: Page.size).marking(list)
        #expect(marked.filter(\.standsApart).isEmpty)
    }

    @Test("A label in the next column doesn't join a paragraph above the footer")
    func labelInNextColumn() throws {
        let blocks = try Page.blocks { page in
            page.lines(["The left column has text", "without an end"], x: Page.leftColumn, top: 688)
            page.lines(["Notes", "Treasure"], x: Page.rightColumn, top: 688)
            page.line(Self.footer, x: Page.leftColumn, top: 770)
        }
        #expect(blocks.map(\.summary).first == "p:The left column has text without an end")
    }

    /// The blocks of twelve pages, each with a line of its own and a numbered line that changes sides, as in a book.
    private func numberedPages(top: CGFloat) throws -> [[String]] {
        let words = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
        let pages = words.enumerated().map { index, word in
            var page = Page()
            page.line("Body text of page \(word)", x: Page.leftColumn, top: 300)
            page.line("\(Self.footer) \(index + 1)", x: index.isMultiple(of: 2) ? 400 : Page.leftColumn, top: top)
            return page
        }
        return try Page.blocks(of: pages).map { $0.map(\.summary) }
    }

    @Test("A footer with a page number is left out on page 9 and on page 10, left and right")
    func numberedFooter() throws {
        #expect(try numberedPages(top: 770).allSatisfy { $0.count == 1 })
    }

    @Test("Numbers of different lengths inside a line at the top are content, such as a game card's points")
    func numbersInsideLine() throws {
        let pages = ["7", "77", "777", "7777"].map { number in
            var page = Page()
            page.line("Worth \(number) points", x: Page.leftColumn, top: 40)
            page.line("Body text of the page with \(number.count) digits", x: Page.leftColumn, top: 300)
            return page
        }
        #expect(try Page.blocks(of: pages).allSatisfy { $0.count == 2 })
    }

    @Test("At the side of a page, numbers of different lengths are still different text")
    func numbersAtTheSide() throws {
        let pages = ["7", "77", "777", "7777"].map { number in
            var page = Page()
            page.line("Body text of the page with \(number.count) digits", x: 150, top: 300)
            page.line("Level \(number)", x: 30, top: 500)
            return page
        }
        #expect(try Page.blocks(of: pages).allSatisfy { $0.count == 2 })
    }

    @Test("A footer of two lines stands apart as one")
    func twoLines() throws {
        let footer = [Self.footer, "and its second line"]
        let summaries = try summaries(lastTop: 690) { $0.lines(footer, x: Page.leftColumn, top: 758) }
        #expect(summaries.last == "p:\(Self.footer) and its second line")
    }

    @Test("The last line of text low on the page stays with its paragraph")
    func lastLine() throws {
        let blocks = try Page.blocks { page in
            let lines = ["This paragraph goes down", "to the foot of the page,", "Where it ends"]
            page.lines(lines, x: Page.leftColumn, top: 746)
        }
        #expect(blocks.map(\.summary) == ["p:This paragraph goes down to the foot of the page, Where it ends"])
    }

    /// A limit, not a wish: without a gap nothing tells a footer from a last line, and losing neither comes first.
    @Test("A footer right below the text is still taken for its last line")
    func withoutGap() throws {
        let blocks = try Page.blocks { page in
            let lines = ["This paragraph goes down", "to the foot of the page", Self.footer]
            page.lines(lines, x: Page.leftColumn, top: 746)
        }
        #expect(blocks.map(\.summary) == ["p:This paragraph goes down to the foot of the page \(Self.footer)"])
    }
}

extension StatBlockTests {
    /// The blocks of each page, with a stat block whose last line is at 700 from the top and `line` at 770.
    private func blocks(pageCount: Int = 1, footLine line: String) throws -> [[TextBlock]] {
        try Page.blocks(of: (1...pageCount).map { _ in
            var page = Page()
            drawGwibble(on: &page, x: Page.leftColumn, top: 566)
            page.lines(Self.bodyLines, x: Page.rightColumn, top: 100)
            page.line(line, x: Page.leftColumn, top: 770, font: .sans)
            return page
        })
    }

    private func lastEntry(in blocks: [TextBlock]) -> String? {
        PluckModel.statBlocks(in: blocks).first?.entries.last?.text
    }

    @Test("A footer below a stat block is a paragraph of its own", arguments: [1, 2])
    func footerBelow(pageCount: Int) throws {
        for blocks in try blocks(pageCount: pageCount, footLine: "Example Footer Line") {
            #expect(lastEntry(in: blocks) == "[one-action] shortsword +9 (agile), Damage 1d6-1 piercing")
            #expect(blocks.map(\.summary).contains("p:Example Footer Line"))
        }
    }

    @Test("A sentence that goes on after a gap at the foot of the page stays in the stat block")
    func sentenceRunsOn() throws {
        #expect(lastEntry(in: try blocks(footLine: "or slashing")[0]) == "or slashing")
    }
}
