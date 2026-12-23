import XCTest

extension XCTestCase {
    /// On an iPhone in portrait, About and Settings are under More, where these tests don't look (#106). Call it before
    /// the first look for one of them: every failure after it is expected, and a test that passes again fails as a
    /// reminder to remove this. The iPad has room for every button.
    @MainActor
    func expectFailureOfTheCrowdedToolbarOnAPhone() {
        guard UIDevice.current.userInterfaceIdiom == .phone else { return }
        XCTExpectFailure("mapsmith#106: About and Settings are under More on an iPhone in portrait")
    }
}
