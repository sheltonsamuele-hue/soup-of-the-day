import XCTest

final class SoupUITests: XCTestCase {
    func testSaveTaskAndRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        let title = "Schedule the dentist"
        let field = app.textFields["taskField"]
        XCTAssertTrue(field.waitForExistence(timeout: 30))
        field.tap()
        field.typeText(title + "\n")
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 10))

        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 30))

        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "install-test"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
