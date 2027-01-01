import CoreGraphics

/// How one axis of the map is cut into pages that meet on grid lines. Pages between two others hold whole squares; the
/// first and the last may be as large as the paper allows.
struct GridAxisCut {
    let length: CGFloat
    let tile: CGFloat
    let minimumSliver: CGFloat
    /// The size of a square, and where one line lies. All in pixels.
    let spacing: CGFloat
    let firstLine: CGFloat

    /// Where the first and the last seam lie, and what stays off before the first page and after the last.
    private struct Choice {
        let firstSeam: CGFloat
        let near: CGFloat
        let far: CGFloat
        var loss: CGFloat { near + far }

        /// Leaves off no more at either end, and less at one.
        func sparesMore(than other: Choice) -> Bool {
            near <= other.near && far <= other.far && loss < other.loss
        }
    }

    /// The whole squares that fit on a page between two seams.
    private var squaresPerPage: Int { Int((tile / spacing + 1e-6).rounded(.down)) }

    func pages(alignment: CGFloat) -> AxisPages? {
        guard let spans = spans(alignment: alignment), let first = spans.first, let last = spans.last
        else { return nil }
        // Rounding can make a whole pixel of a part of one: that isn't a strip anybody misses.
        let left = length - (last.upperBound - first.lowerBound)
        return AxisPages(spans: spans, slack: left > 1 ? left : 0)
    }

    /// The spans on the fewest pages that leave off nothing, or less than `minimumSliver`; nil when that takes more
    /// than `TilePlanner.maximumPagesPerSide`. Where there is a choice, `alignment` 0.5 leaves off least; toward 0 more
    /// of the far end goes, toward 1 more of the near end.
    func spans(alignment: CGFloat) -> [Range<CGFloat>]? {
        guard length > 0, tile > 0, spacing > 0, squaresPerPage > 0 else { return nil }
        let onePage = AxisCut(length: length, tile: tile, minimumSliver: minimumSliver).spans(alignment: alignment)
        if onePage.count == 1 { return onePage }
        for count in 2...TilePlanner.maximumPagesPerSide {
            let choices = choices(pages: count)
            if let choice = pick(from: choices, alignment: alignment) { return spans(of: choice, pages: count) }
        }
        return nil
    }

    /// The lines the first seam can lie on, from the near end to the far one, without those that only lose more.
    private func choices(pages: Int) -> [Choice] {
        let inner = CGFloat((pages - 2) * squaresPerPage) * spacing
        let start = firstLine - (firstLine / spacing).rounded(.down) * spacing
        let all = (0...squaresPerPage + Int(minimumSliver / spacing) + 1).compactMap { index -> Choice? in
            let seam = start + CGFloat(index) * spacing, last = seam + inner
            // A page under a pixel isn't one.
            guard seam >= 1, last <= length - 1 else { return nil }
            let choice = Choice(firstSeam: seam, near: max(0, seam - tile), far: max(0, length - last - tile))
            return choice.loss < max(1, minimumSliver) ? choice : nil
        }
        return all.filter { choice in !all.contains { $0.sparesMore(than: choice) } }
    }

    private func pick(from choices: [Choice], alignment: CGFloat) -> Choice? {
        guard let least = choices.map(\.loss).min() else { return nil }
        // Nothing to leave off: the first page is as full as it can be, as without the grid.
        if least < 1 { return choices.last { $0.loss < 1 } }
        let best = choices.indices.filter { choices[$0].loss < least + 1 }
        let middle = best[best.count / 2], along = min(max(alignment, 0), 1)
        let index = along < 0.5 ? CGFloat(middle) * along * 2
            : CGFloat(middle) + CGFloat(choices.count - 1 - middle) * (along - 0.5) * 2
        return choices[Int(index.rounded())]
    }

    /// Each seam is rounded from its own line, so a square of 150.2 pixels doesn't add up to a pixel off per page.
    private func spans(of choice: Choice, pages: Int) -> [Range<CGFloat>] {
        let seams = (0..<pages - 1).map { page in
            (choice.firstSeam + CGFloat(page * squaresPerPage) * spacing).rounded()
        }
        let edges = [choice.near.rounded()] + seams + [(length - choice.far).rounded()]
        return zip(edges, edges.dropFirst()).map { $0..<$1 }
    }
}
