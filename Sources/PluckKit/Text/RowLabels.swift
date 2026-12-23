import CoreGraphics

/// Tells the labels down the side of a form, such as "Initiative" on each creature's combat sheet, from the side tabs
/// of a book. Both repeat in the same place at the edge of the page, and both can have text beside them. But a label
/// has its value beside it on nearly every page, on the same baseline and equally far away. Beside a tab stands the
/// page's own text, which lines up with it only by chance.
struct RowLabels {
    private static let baselineTolerance: CGFloat = 1.5
    private static let distanceTolerance: CGFloat = 3
    /// The share of a label's pages that have its value in its place. In real PDFs, labels like "Initiative" had it on
    /// 85% to 100% of theirs, and side tabs, whose neighbors share the body text's line grid, on at most 70%.
    private static let minimumShare = 0.8

    /// For each repeated line, the distance to its neighbor on each page it is on, nil without one.
    private var distances: [String: [CGFloat?]] = [:]

    /// The repeated lines that are labels.
    var keys: Set<String> { Set(distances.filter { Self.isSteady($0.value) }.keys) }

    /// Notes what stands beside a repeated line at the side of a page.
    mutating func add(_ fragment: TextFragment, key: String, on page: PageContent) {
        distances[key, default: []].append(Self.distanceToNeighbor(of: fragment, on: page))
    }

    /// How far the nearest text further into the page is, on the same baseline. The same text again is no value: a
    /// sheet of cards prints its copyright line once for each.
    private static func distanceToNeighbor(of fragment: TextFragment, on page: PageContent) -> CGFloat? {
        let frame = fragment.frame
        let isOnLeft = frame.midX < page.size.width / 2
        return (page.fragments + page.fieldValues)
            .filter { !$0.isPicture && $0.text != fragment.text }
            .filter { abs($0.frame.maxY - frame.maxY) <= baselineTolerance }
            .map { isOnLeft ? $0.frame.minX - frame.maxX : frame.minX - $0.frame.maxX }
            .filter { $0 >= 0 }
            .min()
    }

    private static func isSteady(_ distances: [CGFloat?]) -> Bool {
        let known = distances.compactMap { $0 }.sorted()
        guard !known.isEmpty else { return false }
        let median = known[known.count / 2]
        let steady = known.filter { abs($0 - median) <= distanceTolerance }
        return Double(steady.count) >= Double(distances.count) * minimumShare
    }
}
