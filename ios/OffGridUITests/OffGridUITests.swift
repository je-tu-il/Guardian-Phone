import XCTest

final class OffGridUITests: XCTestCase {
    @MainActor
    func testFirstLaunchOffersSetup() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Commencer"].waitForExistence(timeout: 10))
        app.buttons["Commencer"].tap()
        XCTAssertTrue(app.buttons["Ouvrir Raccourcis"].waitForExistence(timeout: 5))
    }
}
