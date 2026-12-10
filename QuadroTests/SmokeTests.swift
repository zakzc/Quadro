import Testing
@testable import Quadro

@Suite struct SmokeTests {
    /// Confirms the test target links against the app.
    @Test func appModuleLoads() {
        _ = RootView()
    }
}
