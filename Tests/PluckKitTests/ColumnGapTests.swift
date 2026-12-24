import CoreGraphics
@testable import PluckKit
import Testing

/// Which gaps in the text of a page separate columns. A full line is as wide as both columns together.
@Suite("Gaps between columns")
struct ColumnGapTests {
    private typealias Page = TextPage
    private static let fullLine = "A line that runs from the left edge of the page all the way to the right"

    /// One line of text with its left and right edges, 10 points high.
    private func line(_ text: String, _ edges: ClosedRange<CGFloat>, top: CGFloat) -> LayoutItem {
        let style = CharacterStyle(fontName: "Body", size: 10, isBold: false, isItalic: false)
        let characters = text.map { StyledCharacter(text: String($0), style: style) }
        let frame = CGRect(x: edges.lowerBound, y: top, width: edges.upperBound - edges.lowerBound, height: 10)
        return .fragment(TextFragment(frame: frame, characters: characters))
    }

    private func texts(of items: [LayoutItem]) -> [[String]] {
        ColumnAnalyzer().columns(of: items).map { column in
            column.map { item in if case .fragment(let fragment) = item { fragment.text } else { "" } }
        }
    }

    /// Three entries of a column, each a row of two traits above full lines. The first two rows leave the same gap
    /// between their traits, and the second trait of the third lies across it.
    @Test("Rows of traits between the full lines of a column don't split it")
    func rowsOfTraits() {
        let rows: [KeyValuePairs<String, ClosedRange<CGFloat>>] = [
            ["AB": 60...64, "BC": 68...72, "CD": 76...80, "DE": 90...120], ["EF": 60...80, "GH": 90...120],
            ["I": 60...66, "JKLM": 74...120]
        ]
        var items: [LayoutItem] = []
        for (index, row) in rows.enumerated() {
            let top = 100 + CGFloat(index) * 60
            items += row.map { line($0.key, $0.value, top: top) }
            items += (1...3).map { line("Text \(index)\($0)", 60...280, top: top + CGFloat($0) * 12) }
        }
        #expect(texts(of: items) == [[
            "AB", "BC", "CD", "DE", "Text 01", "Text 02", "Text 03", "EF", "GH", "Text 11", "Text 12", "Text 13",
            "I", "JKLM", "Text 21", "Text 22", "Text 23"
        ]])
    }

    @Test("Two short columns below many full lines are still two", arguments: [4, 12, 30])
    func shortColumnsBelowText(lineCount: Int) throws {
        let blocks = try Page.blocks { page in
            let fullLines = Array(repeating: Self.fullLine + ".", count: lineCount)
            let top = page.lines(fullLines, x: Page.leftColumn, top: 100) + 12
            page.lines(["The left column", "has four lines", "of its own", "and ends."], x: Page.leftColumn, top: top)
            page.lines(["The right one", "has as many", "lines, and", "ends too."], x: Page.rightColumn, top: top)
        }
        #expect(blocks.map(\.summary).suffix(2) == [
            "p:The left column has four lines of its own and ends.", "p:The right one has as many lines, and ends too."
        ])
    }
}
