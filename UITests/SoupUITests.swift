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
        let field = app.textFields["newReminder"]
        let ready = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in connect.exists || field.exists }, object: nil
        )
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed)
        if connect.exists {
            connect.tap()
            let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 15))
            let allow = alert.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Allow'")).firstMatch
            // The system ignores taps while the alert is still appearing.
            for _ in 0..<5 where alert.exists {
                sleep(2)
                if allow.exists { allow.tap() }
                _ = alert.waitForNonExistence(timeout: 5)
            }
            XCTAssertFalse(alert.exists, alert.debugDescription)
        }

        let name = "Soup \(Int(Date().timeIntervalSince1970))"
        XCTAssertTrue(field.waitForExistence(timeout: 30), app.debugDescription)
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
