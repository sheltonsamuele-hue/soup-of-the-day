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

    /// Runs against the simulator's real Reminders data.
    func testRemindersAddEditCompleteUndo() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let open = app.buttons["Open my reminders"]
        XCTAssertTrue(open.waitForExistence(timeout: 30))
        if !open.isHittable { app.swipeUp() }
        open.tap()

        let connect = app.buttons["Connect Reminders"]
        if connect.waitForExistence(timeout: 5) {
            connect.tap()
            let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 15))
            alert.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Allow'")).firstMatch.tap()
        }

        let name = "Soup \(Int(Date().timeIntervalSince1970))"
        let field = app.textFields["newReminder"]
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap()
        field.typeText(name + "\n")
        let complete = app.buttons["Complete \(name)"]
        XCTAssertTrue(complete.waitForExistence(timeout: 15))

        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ",")).firstMatch.tap()
        let title = app.descendants(matching: .any)["editTitle"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.tap()
        title.typeText(" edited")
        app.buttons["Save"].tap()
        let edited = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Complete' AND label CONTAINS 'edited'")).firstMatch
        XCTAssertTrue(edited.waitForExistence(timeout: 15))

        // Reopen the app to prove the change was saved in Reminders, not just on screen.
        app.terminate()
        app.launch()
        XCTAssertTrue(open.waitForExistence(timeout: 30))
        if !open.isHittable { app.swipeUp() }
        open.tap()
        XCTAssertTrue(edited.waitForExistence(timeout: 20))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "reminders"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        edited.tap()
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 15))
        XCTAssertTrue(edited.waitForNonExistence(timeout: 10))
        undo.tap()
        XCTAssertTrue(edited.waitForExistence(timeout: 15))
    }
}
