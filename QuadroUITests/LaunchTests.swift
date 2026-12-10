import XCTest

final class LaunchTests: XCTestCase {
    /// The app launches and shows a window.
    @MainActor func testAppLaunches() {
        let app = XCUIApplication()
        app.launch()
        app.activate()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5))
    }
}
