import CoreGraphics

/// Finds the lines at the foot of a page that stand apart from its text, such as a footer in a PDF too short for
/// `DocumentProfile` to see it repeat. They are kept, as paragraphs of their own: a line that was the last of the
/// text after all is then still there.
struct FootLines {
    /// How far below the text a line stands apart, in heights of the line above it.
    static let clearGap: CGFloat = 1.5

    let pageSize: CGSize

    /// The fragments, with the lines that stand apart marked.
    func marking(_ fragments: [TextFragment]) -> [TextFragment] {
        fragments.map { fragment in
            var marked = fragment
            marked.standsApart = standsApart(fragment, among: fragments)
            return marked
        }
    }

    private func standsApart(_ line: TextFragment, among fragments: [TextFragment]) -> Bool {
        guard !line.isPicture, DocumentProfile.isAtBottom(line.frame, of: pageSize) else { return false }
        // Up through the lines at normal spacing, as in a footer of two lines, to the text they stand under.
        var top = line
        while let above = nearest(above: top, in: fragments) {
            if top.frame.minY - above.frame.maxY >= above.frame.height * Self.clearGap {
                return !runsOn(from: above, into: top)
            }
            guard DocumentProfile.isAtBottom(above.frame, of: pageSize) else { return false }
            top = above
        }
        return false
    }

    /// The lowest line above `line` that is over or under some part of it.
    private func nearest(above line: TextFragment, in fragments: [TextFragment]) -> TextFragment? {
        fragments.filter { other in
            !other.isPicture && other.frame.midY < line.frame.minY
                && other.frame.minX < line.frame.maxX && other.frame.maxX > line.frame.minX
        }.max { $0.frame.maxY < $1.frame.maxY }
    }

    /// Whether a sentence goes on from one line to the next.
    private func runsOn(from above: TextFragment, into line: TextFragment) -> Bool {
        line.text.first?.isLowercase == true && above.text.last.map { !".!?:".contains($0) } == true
    }
}
