import Foundation
@testable import PluckKit
import Testing

@Suite("Finding info boxes and page furniture")
struct TextBoxTests {
    private typealias Page = TextPage

    private func twoColumnPage(_ decorate: (inout Page) -> Void) throws -> [TextBlock] {
        try Page.blocks { page in
            page.lines(["Left column text one", "left column text two", "left column text three",
                        "left column text four", "left column text five", "left column text six."],
                       x: Page.leftColumn, top: 100)
            page.lines(["Right column starts", "above the box."], x: Page.rightColumn, top: 100)
            decorate(&page)
            page.lines(["Right column resumes", "below the box."], x: Page.rightColumn, top: 250)
        }
    }

    @Test("Text on a filled panel is a sidebar, kept whole and in its place in the column")
    func sidebar() throws {
        let blocks = try twoColumnPage { page in
            page.panel(x: Page.rightColumn - 8, top: 140, width: 220, height: 80)
            page.line("WHERE ON GOLARION?", x: Page.rightColumn, top: 160, font: .display, size: 12)
            page.lines(["The story takes place in", "the River Kingdoms."], x: Page.rightColumn, top: 180)
        }
        #expect(blocks.map(\.summary) == [
            "p:Left column text one left column text two left column text three left column text four "
                + "left column text five left column text six.",
            "p:Right column starts above the box.",
            "sidebar[h3:WHERE ON GOLARION? | p:The story takes place in the River Kingdoms.]",
            "p:Right column resumes below the box."
        ])
    }

    @Test("A passage between two rules is a callout")
    func callout() throws {
        let blocks = try twoColumnPage { page in
            page.rule(x: Page.rightColumn, top: 145, width: 200)
            page.lines(["Thank goodness you came!", "Do come inside."], x: Page.rightColumn, top: 165)
            page.rule(x: Page.rightColumn, top: 190, width: 200)
        }
        #expect(blocks.map(\.summary).contains("callout[p:Thank goodness you came! Do come inside.]"))
        #expect(blocks.last?.summary == "p:Right column resumes below the box.")
    }

    @Test("A callout that runs from the foot of one column to the head of the next is one passage")
    func calloutAcrossColumns() throws {
        let blocks = try Page.blocks { page in
            page.lines(["Body text in the left", "column runs for a few", "lines so that it is the",
                        "typeface most used", "and then it ends."], x: Page.leftColumn, top: 100)
            page.rule(x: Page.leftColumn, top: 640, width: 200)
            page.lines(["Greta looks around and", "asks what manner of"], x: Page.leftColumn, top: 660, font: .sans)
            page.lines(["madness just happened", "in the council hall."], x: Page.rightColumn, top: 100, font: .sans)
            page.rule(x: Page.rightColumn, top: 130, width: 200)
            page.lines(["Body text resumes in", "the right column here."], x: Page.rightColumn, top: 160)
        }
        #expect(blocks.map(\.summary) == [
            "p:Body text in the left column runs for a few lines so that it is the typeface most used "
                + "and then it ends.",
            "callout[p:Greta looks around and asks what manner of madness just happened in the council hall.]",
            "p:Body text resumes in the right column here."
        ])
    }

    @Test("Rules that separate the rows of a list do not make callouts")
    func rulesBetweenRows() throws {
        let blocks = try Page.blocks { page in
            for (index, name) in ["MITFLIT", "GWIBBLE", "BLOODSEEKER"].enumerated() {
                let top = 100 + CGFloat(index) * 50
                page.line(name, x: Page.leftColumn, top: top, font: .display, size: 12)
                page.rule(x: Page.leftColumn, top: top + 6, width: 200)
                page.line("Page 21; art on page 28", x: Page.leftColumn, top: top + 22)
            }
        }
        #expect(blocks.map(\.summary) == [
            "h3:MITFLIT", "p:Page 21; art on page 28", "h3:GWIBBLE", "p:Page 21; art on page 28",
            "h3:BLOODSEEKER", "p:Page 21; art on page 28"
        ])
    }

    @Test("A callout cut by a page break is put back together")
    func calloutAcrossPages() throws {
        var first = Page()
        first.lines(["Body text on page one", "runs for several lines", "so that its typeface is",
                     "the one most used", "which ends here."], x: Page.leftColumn, top: 100)
        first.rule(x: Page.leftColumn, top: 640, width: 200)
        first.lines(["A shaggy dog bolts down", "the street and a voice"], x: Page.leftColumn, top: 660, font: .sans)
        var second = Page()
        second.lines(["calls after it from far", "away in the fog."], x: Page.leftColumn, top: 100, font: .sans)
        second.rule(x: Page.leftColumn, top: 130, width: 200)
        second.lines(["Body text on page two", "also runs for a while", "before it finally stops",
                      "which ends here."], x: Page.leftColumn, top: 160)

        let joined = TextFlow.join(try Page.blocks(of: [first, second]))
        #expect(joined.map(\.summary) == [
            "p:Body text on page one runs for several lines so that its typeface is the one most used "
                + "which ends here.",
            "callout[p:A shaggy dog bolts down the street and a voice calls after it from far away in the fog.]",
            "p:Body text on page two also runs for a while before it finally stops which ends here."
        ])
    }

    @Test("Running headers, footers and page numbers are left out")
    func runningElements() throws {
        let words = ["Alpha", "Bravo", "Charlie", "Delta"]
        let pages = (1...4).map { number in
            var page = Page()
            page.line("The Mosquito Witch", x: 240, top: 40, font: .display, size: 14)
            page.lines(["\(words[number - 1]) is the word", "for \(words[4 - number])."], x: Page.leftColumn, top: 100)
            page.line("Pathfinder Society Scenario", x: 220, top: 760, font: .display)
            page.line("\(number)", x: 300, top: 778)
            return page
        }
        let blocks = try Page.blocks(of: pages)
        #expect(blocks.map { $0.map(\.summary) } == [
            ["p:Alpha is the word for Delta."], ["p:Bravo is the word for Charlie."],
            ["p:Charlie is the word for Bravo."], ["p:Delta is the word for Alpha."]
        ])
    }

    /// The first page's footer stands 1.4 points to the left of the others', across a line of the grid that places are
    /// compared on. That is the same place on a cover of a slightly different size, and on no other page.
    @Test("A footer a little off is left out only on a page of a slightly different size", arguments: [
        (growth: CGSize(width: -2.88, height: 0.36), isLeftOut: true),
        (growth: CGSize.zero, isLeftOut: false),
        (growth: CGSize(width: 612, height: 0), isLeftOut: false)
    ])
    func runningElementsSlightlyOff(growth: CGSize, isLeftOut: Bool) throws {
        let words = ["one", "two", "three", "four", "five", "six"]
        let pages = words.map { word in
            var page = Page()
            page.line("Body text of page \(word)", x: Page.leftColumn, top: 300)
            if word == "one" { page.growth = growth }
            page.line("Printed for A. Player", x: Page.leftColumn + (word == "one" ? -0.9 : 0.5), top: 750)
            return page
        }
        let blocks = try Page.blocks(of: pages).map { $0.map(\.summary) }
        #expect(blocks[0] == ["p:Body text of page one"] + (isLeftOut ? [] : ["p:Printed for A. Player"]))
        #expect(blocks[1...].allSatisfy { $0.count == 1 })
    }

    /// The heights cover a whole cell of the grid, so that nearness to a line of it can't widen the match.
    @Test("A line in the margin that stands further off than that is kept", arguments: [6.5, 8], [0, 0.36])
    func similarLineElsewhere(distance: Double, growth: Double) throws {
        for step in 0..<20 {
            let top = 730 + CGFloat(step) * 0.3
            let pages = (0..<6).map { index in
                var page = Page()
                if index == 0 { page.growth.height = growth }
                page.line("Printed for A. Player", x: Page.leftColumn, top: index == 0 ? top + distance : top)
                return page
            }
            let cover = try Page.blocks(of: pages)[0]
            #expect(cover.map(\.summary) == ["p:Printed for A. Player"], "line at \(top)")
        }
    }

    @Test("The labels of a form that repeats on several pages are kept")
    func repeatedFormLabels() throws {
        let sheets = [(name: "Ogre", move: "9", armor: "17", agility: "low"),
                      (name: "Wolf", move: "14", armor: "15", agility: "high"),
                      (name: "Bandit", move: "10", armor: "18", agility: "fair"),
                      (name: "Harpy", move: "12", armor: "16", agility: "good")]
        let pages = sheets.map { sheet in
            var page = Page()
            page.line("The \(sheet.name) fights here", x: 200, top: 130)
            // As a form does it: the labels first, the values later. Drawn in turn, PDFKit gives them as one line.
            for (row, label) in ["Move", "Armor", "Agility"].enumerated() {
                page.line(label, x: 30, top: 300 + CGFloat(row) * 40)
            }
            for (row, value) in [sheet.move, sheet.armor, sheet.agility].enumerated() {
                page.line(value, x: 130, top: 300 + CGFloat(row) * 40)
            }
            return page
        }
        for (blocks, sheet) in zip(try Page.blocks(of: pages), sheets) {
            #expect(blocks.map(\.summary) == [
                "p:Move", "p:Armor", "p:Agility", "p:The \(sheet.name) fights here",
                "p:\(sheet.move)", "p:\(sheet.armor)", "p:\(sheet.agility)"
            ])
        }
    }

    /// The body text lines up with the tab on two of the four pages, as it does by chance in a book.
    @Test("A side tab is left out, also where the page's text is on its baseline", arguments: [30, 540])
    func sideTab(x: CGFloat) throws {
        let pages = (0..<4).map { index in
            var page = Page()
            page.lines(["The road winds on through", "the hills until nightfall"], x: 200, top: index < 2 ? 300 : 305)
            page.line("Spells", x: x, top: 300)
            return page
        }
        for blocks in try Page.blocks(of: pages) {
            #expect(blocks.map(\.summary) == ["p:The road winds on through the hills until nightfall"])
        }
    }

    @Test("A line that is only beside itself, as on a sheet of cards, is left out")
    func repeatedLineBesideItself() throws {
        let pages = (0..<4).map { _ in
            var page = Page()
            page.lines(["The road winds on through", "the hills until nightfall"], x: 200, top: 300)
            for x: CGFloat in [10, 524] { page.line("(c) A. Player", x: x, top: 500) }
            return page
        }
        for blocks in try Page.blocks(of: pages) {
            #expect(blocks.map(\.summary) == ["p:The road winds on through the hills until nightfall"])
        }
    }

    @Test("A sidebar that recurs in the same place on several pages is content, not a running header")
    func recurringSidebar() throws {
        let words = ["Alpha", "Bravo", "Charlie", "Delta"]
        let pages = words.map { word in
            var page = Page()
            page.lines(["\(word) opens this page", "with a sentence of its own."], x: Page.leftColumn, top: 300)
            page.panel(x: Page.rightColumn - 8, top: 280, width: 220, height: 70)
            page.line("ADJUSTING DIFFICULTY", x: Page.rightColumn, top: 300, font: .display, size: 12)
            page.lines(["Add one creature to", "make the fight harder."], x: Page.rightColumn, top: 320)
            return page
        }
        let blocks = try Page.blocks(of: pages)
        #expect(blocks.allSatisfy { page in
            page.last?.summary == "sidebar[h3:ADJUSTING DIFFICULTY | p:Add one creature to make the fight harder.]"
        })
    }

    @Test("A paragraph cut by a page break is rejoined; a finished one is not")
    func paragraphAcrossPages() {
        let cut: [[TextBlock]] = [[.paragraph([TextRun("The party heads")])], [.paragraph([TextRun("north at dawn.")])]]
        let finished: [[TextBlock]] = [[.paragraph([TextRun("They rest.")])], [.paragraph([TextRun("Morning comes.")])]]

        #expect(TextFlow.join(cut).map(\.summary) == ["p:The party heads north at dawn."])
        #expect(TextFlow.join(finished).count == 2)
    }
}
