import Foundation

/// What is on show, in words, for the status bar. With pages chosen it says that the rest is hidden: on an iPhone
/// the pages are on a screen of their own, and images left out would look missing (pluck#119).
extension PluckModel {
    /// How many images are shown, such as "12 images · 2 selected" or "3 of 12 images · 4 pages chosen".
    public var imageSummary: String {
        var parts = [shownImageCount]
        if let chosenPages { parts.append(chosenPages) }
        if !selectedImages.isEmpty { parts.append("\(selectedImages.count) selected") }
        if library.failureCount > 0 { parts.append("\(library.failureCount) unreadable") }
        return parts.joined(separator: " · ")
    }

    /// How much text is shown, such as "12 pages · 3400 words · Markdown" or "2 of 12 pages · …".
    public var textSummary: String {
        let words = visibleText.split { $0.isWhitespace }.count
        return [shownPageCount, Self.count(words, "word"), textFormat.displayName].joined(separator: " · ")
    }

    private var shownImageCount: String {
        let shown = visibleImages.count
        guard !selectedPages.isEmpty else { return Self.count(shown, "image") }
        return "\(shown) of \(Self.count(images(onPages: []).count, "image"))"
    }

    private var shownPageCount: String {
        guard !selectedPages.isEmpty else { return Self.count(visibleTextPageCount, "page") }
        return "\(visibleTextPageCount) of \(Self.count(pageCount, "page"))"
    }

    /// One page by its number, several by how many they are; nil with none chosen, which shows them all.
    private var chosenPages: String? {
        guard let first = selectedPages.first else { return nil }
        return selectedPages.count == 1 ? "page \(first + 1) only" : "\(selectedPages.count) pages chosen"
    }
}
