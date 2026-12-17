import XCTest

/// The App Store's pictures: tabletop-kit's `store-screenshots.sh` runs these on an iPhone, an iPhone Duo and an
/// iPad, numbered in the order the store shows them. They open the PDF named by `TEST_RUNNER_STORE_PDF`, since the
/// app has no PDFs of its own: the sample adventure kept with the store listing. Skipped unless that and the folder
/// to save into are set:
///
///     TEST_RUNNER_STORE_PDF="$PWD/../tableside-store/pluck/sample-scenario/The Sleeping Lantern.pdf" \
///         ../tabletop-kit/scripts/store-screenshots.sh ios/Pluck.xcodeproj Pluck-iPad <out-dir>
final class StoreScreenshots: PluckUITestCase {
    /// Pages of the sample adventure, by what they show.
    private enum Page {
        static let adventureStart = 3
        static let map = 6
        static let treasure = 7
        static let statBlocks = 9
        static let moreStatBlocks = 10
    }

    private var folder: URL!

    private var isPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    override func setUp() async throws {
        try await super.setUp()
        let environment = ProcessInfo.processInfo.environment
        let path = environment["SCREENSHOT_DIR"] ?? ""
        try XCTSkipIf(path.isEmpty, "Set SCREENSHOT_DIR to make the store screenshots.")
        let pdf = environment["STORE_PDF"] ?? ""
        try XCTSkipIf(pdf.isEmpty, "Set STORE_PDF to the PDF to show.")
        folder = URL(fileURLWithPath: path)
        app.launchEnvironment["UITestSampleFile"] = pdf
    }

    func test01ImagesBesideThePages() throws {
        open()
        showPages()
        try save("01-images")
    }

    func test02OnePagesImages() throws {
        open()
        choosePage(Page.treasure)
        hidePages()
        // The subject is the page's images: fail rather than save a picture of the navigator.
        XCTAssertTrue(images.firstMatch.isHittable, app.debugDescription)
        try save("02-page")
    }

    func test03SelectedImages() throws {
        open()
        showPagesBesideTheImages()
        for index in [0, 3, 4] { images.element(boundBy: index).tap() }
        try save("03-selected")
    }

    func test04RotateAndFlip() throws {
        open()
        showPagesBesideTheImages()
        images.element(boundBy: 4).tap()
        app.buttons["Rotate and Flip"].tap()
        XCTAssertTrue(app.buttons["Rotate Left"].waitForExistence(timeout: 5), app.debugDescription)
        try save("04-rotate")
    }

    func test05StatBlocks() throws {
        open(textFormat: "html")
        choosePage(Page.statBlocks)
        showText(containing: "DUST-BOUND DELVER")
        try save("05-stat-blocks")
    }

    func test06StatBlocksAsMarkdown() throws {
        open(textFormat: "markdown")
        choosePage(Page.moreStatBlocks)
        showText(containing: "statblock")
        try save("06-markdown")
    }

    func test07AdventureText() throws {
        open(textFormat: "html")
        choosePage(Page.adventureStart)
        showText(containing: "Adventure Background")
        try save("07-text")
    }

    func test08Export() throws {
        open()
        choosePage(Page.map)
        hidePages()
        images.element(boundBy: 0).tap()
        app.buttons["Export"].tap()
        XCTAssertTrue(app.buttons["Export All Shown…"].waitForExistence(timeout: 5), app.debugDescription)
        try save("08-export")
    }
}

// MARK: - Steps

extension StoreScreenshots {
    /// Launches with the adventure and waits until every page has been scanned.
    private func open(textFormat: String = "markdown") {
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["-textFormat", textFormat, "-thumbnailSize", isPhone ? "110" : "180",
                               "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(images.firstMatch.waitForExistence(timeout: 60), app.debugDescription)
        let scanning = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Scanning")).firstMatch
        let finished = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: scanning)
        wait(for: [finished], timeout: 120)
    }

    /// Shows the page navigator: a screen of its own on the iPhone, a column on the iPad.
    private func showPages() {
        guard !pageRow(1).isHittable else { return }
        let toggle = app.buttons[isPhone ? "BackButton" : "Show Sidebar"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), app.debugDescription)
        toggle.tap()
        XCTAssertTrue(pageRow(1).waitForExistence(timeout: 10), app.debugDescription)
    }

    /// The iPad has room for the navigator beside the images; the iPhone shows one or the other.
    private func showPagesBesideTheImages() {
        if !isPhone { showPages() }
    }

    /// Goes back to the images or text, where the navigator covers them.
    private func hidePages() {
        let anyRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Page ")).firstMatch
        guard isPhone, anyRow.exists else { return }
        // Done is in the navigator's footer, where the iPhone Duo's side rail can't leave it out.
        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10), app.debugDescription)
        done.tap()
    }

    /// Narrows the window to one page, scrolling the navigator to it first: a list only holds the rows in view.
    private func choosePage(_ number: Int) {
        showPages()
        let row = pageRow(number)
        for _ in 0..<12 where !isInReach(row) {
            let anyRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Page ")).firstMatch
            // An iPhone's rows are tall, so a swipe can carry the row past the top: go back down then.
            if row.exists, row.frame.midY < app.frame.midY {
                anyRow.swipeDown(velocity: .slow)
            } else {
                anyRow.swipeUp(velocity: .slow)
            }
        }
        XCTAssertTrue(isInReach(row), app.debugDescription)
        row.tap()
        // A tap that missed would save a picture of every page's images.
        let chosen = expectation(for: NSPredicate(format: "selected == true"), evaluatedWith: row)
        wait(for: [chosen], timeout: 5)
        bringIntoView(row)
    }

    /// XCUITest calls a row under the navigator's footer hittable, though a tap there lands on the footer: go by
    /// where the row is, too.
    private func isInReach(_ row: XCUIElement) -> Bool {
        row.isHittable && row.frame.midY < app.frame.maxY - Self.footerHeight
    }

    /// A row tapped at the foot of the list is half hidden: moves it up until all of it shows.
    private func bringIntoView(_ row: XCUIElement) {
        let hidden = row.frame.maxY - (app.frame.maxY - Self.footerHeight)
        guard hidden > 0 else { return }
        // From the middle of the screen: a drag that starts at its foot is the gesture for the Home Screen.
        let start = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: row.frame.midX, dy: app.frame.midY))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -hidden - 40)),
                    withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// The Show All Pages button and the home indicator, which cover the foot of the navigator.
    private static let footerHeight: CGFloat = 90

    private func pageRow(_ number: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Page \(number),")).firstMatch
    }

    /// Switches to the text and waits for it: a web view for HTML, a text view otherwise.
    private func showText(containing words: String) {
        hidePages()
        app.buttons["Text"].tap()
        let inWebView = app.webViews.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
        let inTextView = app.textViews.matching(NSPredicate(format: "value CONTAINS %@", words)).firstMatch
        let shown = expectation(for: NSPredicate { _, _ in inWebView.exists || inTextView.exists },
                                evaluatedWith: nil)
        wait(for: [shown], timeout: 60)
    }

    private func save(_ name: String) throws {
        Thread.sleep(forTimeInterval: 1.5)
        let file = folder.appendingPathComponent("\(name).png")
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: file)
    }
}
