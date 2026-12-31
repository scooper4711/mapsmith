/// Launch arguments that several tests share.
enum UITestLaunch {
    /// A paper and a margin that leave 0.4 squares of the sample's 30 over, which are trimmed.
    static let trimmedEdge = ["-PaperChoice", "a4", "-PaperMarginInches", "0.435"]
    /// The same with nearly a whole square over, enough to see where the trimmed strip is.
    static let wideTrimmedEdge = ["-PaperChoice", "a4", "-PaperMarginInches", "0.5027"]
    /// The strip that `wideTrimmedEdge` trims, as a part of a page's width.
    static let wideTrimmedPart = 0.95 / 7.2625
}
