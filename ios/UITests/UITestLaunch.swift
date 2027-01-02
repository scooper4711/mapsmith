/// Launch arguments that several tests share.
enum UITestLaunch {
    /// The sample map, with the two remembered settings of the edges as they are at the start: a launch argument goes
    /// before what an earlier test left behind.
    static let sample = ["-UITestSample", "-SkipStripsUnderInches", "1.5", "-CutPagesAlongGrid", "1"]
    /// The same, cut into pages that are all as full as the paper allows.
    static let sampleCutAnywhere = ["-UITestSample", "-SkipStripsUnderInches", "1.5", "-CutPagesAlongGrid", "0"]
    /// A paper and a margin where cutting the sample along its grid takes a page more.
    static let costlyGrid = ["-PaperChoice", "a4", "-PaperMarginInches", "0.55"]
    /// A paper and a margin that leave 0.4 squares of the sample's 30 over, which are trimmed when it is cut anywhere.
    static let trimmedEdge = ["-PaperChoice", "a4", "-PaperMarginInches", "0.435"]
    /// The same with nearly a whole square over, enough to see where the trimmed strip is.
    static let wideTrimmedEdge = ["-PaperChoice", "a4", "-PaperMarginInches", "0.5027"]
    /// The strip that `wideTrimmedEdge` trims, as a part of a page's width.
    static let wideTrimmedPart = 0.95 / 7.2625
}
