import XCTest

final class SoupUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launchArguments = ["-startEmpty"]
        app.launch()
        // Later launches in the same test keep what was saved.
        app.launchArguments = []
    }

    private func shot(_ name: String, _ picture: XCUIScreenshot? = nil) {
        let screenshot = XCTAttachment(screenshot: picture ?? app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    private func tap(_ name: String, timeout: TimeInterval = 15) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: timeout), "No \(name) button\n" + app.debugDescription)
        button.tap()
    }

    private func summary(_ text: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "identifier == 'summary' AND label BEGINSWITH %@", text)).firstMatch
    }

    private func addTask(_ title: String) {
        tap("Add")
        let field = app.descendants(matching: .any)["titleField"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 15), app.debugDescription)
        field.tap()
        field.typeText(title)
    }

    private func expectCurrent(_ title: String) {
        let current = app.staticTexts["currentTask"]
        let shows = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in current.exists && current.label == title }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [shows], timeout: 20), .completed, "Expected \(title)\n" + app.debugDescription)
    }

    func testCookATaskUndoItAndRelaunch() {
        XCTAssertTrue(app.staticTexts["Nothing left to cook"].waitForExistence(timeout: 30), app.debugDescription)
        addTask("Call the dentist")
        shot("form")
        tap("Save")
        expectCurrent("Call the dentist")

        tap("Start")
        tap("Done, into the pot")
        XCTAssertTrue(summary("1 done").waitForExistence(timeout: 10))
        shot("done")
        // Undo picks up where it was, still cooking.
        tap("Undo")
        expectCurrent("Call the dentist")
        tap("Done, into the pot")
        XCTAssertTrue(summary("1 done").waitForExistence(timeout: 10))

        addTask("Water the plants")
        tap("Today")
        tap("Save")
        addTask("Plan the garden")
        tap("Save")
        expectCurrent("Water the plants")

        app.terminate()
        app.launch()
        expectCurrent("Water the plants")
        XCTAssertTrue(summary("1 done").exists)
        shot("home")

        tap("Not now")
        tap("Tomorrow")
        expectCurrent("Plan the garden")
        tap("I’m stuck")
        shot("stuck")
        tap("It’s too big")
        let step = app.textFields["stepField"]
        XCTAssertTrue(step.waitForExistence(timeout: 10))
        step.tap()
        step.typeText("Measure the yard")
        tap("Do this first")
        expectCurrent("Measure the yard")

        tap("All tasks")
        XCTAssertTrue(app.buttons["Finish Plan the garden"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Finish Water the plants"].exists)
        shot("list")
        tap("Close")
        tap("Recipes")
        tap("Serve it now")
        XCTAssertTrue(app.staticTexts["Herb soup"].waitForExistence(timeout: 10), app.debugDescription)
        shot("book")
        tap("Close")
    }

    func testPlanTheDayAndTakeTimeOff() {
        tap("My day", timeout: 30)
        shot("day")
        tap("Hours and block-outs")
        XCTAssertTrue(app.staticTexts["Work hours"].waitForExistence(timeout: 10), app.debugDescription)
        shot("hours")
        app.navigationBars.buttons["My day"].firstMatch.tap()
        tap("Reminders and nudges")
        XCTAssertTrue(app.buttons["Turn on notifications"].waitForExistence(timeout: 10), app.debugDescription)
        shot("notices")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Add 1:00'")).firstMatch.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Remove 1:00'")).firstMatch.waitForExistence(timeout: 10))
        app.navigationBars.buttons["My day"].firstMatch.tap()
        tap("Close")

        // Four hours never fit in the standard three and a half hour evening.
        addTask("Paint the fence")
        tap("Today")
        let time = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Time, '")).firstMatch
        time.tap()
        tap("4\u{00A0}h")
        tap("Save")
        expectCurrent("Paint the fence")
        let warning = app.buttons.matching(NSPredicate(format: "label CONTAINS 'over your free time'")).firstMatch
        XCTAssertTrue(warning.waitForExistence(timeout: 10), app.debugDescription)
        shot("overload")
        warning.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'would help most'")).firstMatch.waitForExistence(timeout: 10))
        shot("help")
        tap("Close")

        tap("Time off")
        shot("timeoff")
        tap("Rest of today")
        XCTAssertTrue(app.staticTexts["Enjoy your time off"].waitForExistence(timeout: 10), app.debugDescription)
        shot("resting")
        app.terminate()
        app.launch()
        tap("I’m back", timeout: 30)
        expectCurrent("Paint the fence")
    }

    func testEveryLook() {
        app.terminate()
        app.launchArguments = ["-startEmpty", "-sampleDay"]
        app.launch()
        app.launchArguments = []
        let looks = [
            ("plain", "Plain"), ("trail", "Trail map"), ("night", "Night sky"), ("bold", "Bold shapes"), ("garden", "Greenhouse"),
            ("books", "Bookshelf"), ("reef", "Coral reef"), ("records", "Record player"), ("handheld", "Handheld"),
            ("blueprint", "Blueprint"),
        ]
        for (id, name) in looks {
            tap("Settings", timeout: 30)
            if id == "books" { shot("settings-night") }
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Style'")).firstMatch.tap()
            if id == "plain" {
                XCTAssertTrue(app.buttons["Plain. Just today’s schedule"].waitForExistence(timeout: 10), app.debugDescription)
                shot("looks")
            }
            let choice = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ". ")).firstMatch
            for _ in 0..<4 where !(choice.exists && choice.isHittable) { app.swipeUp() }
            choice.tap()
            XCTAssertTrue(app.staticTexts["\(name) is on."].waitForExistence(timeout: 10), app.debugDescription)
            expectCurrent("Call the dentist")
            shot("look-\(id)")
            if id == "night" {
                tap("Star map")
                sleep(1)
                shot("shelf-night")
                tap("Close")
            }
        }
        // The choice is kept.
        app.terminate()
        app.launch()
        expectCurrent("Call the dentist")
        XCTAssertTrue(app.buttons["Buildings"].exists, app.debugDescription)
    }

    /// Adds the widget to the Home Screen, then starts a task with it while the app is closed.
    func testWidgetStartsATask() throws {
        addTask("Call the dentist")
        tap("Save")
        expectCurrent("Call the dentist")
        app.terminate()

        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func press(_ names: String..., timeout: TimeInterval = 20) {
            let button = home.buttons.matching(NSPredicate(format: "label IN %@", names)).firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: timeout), "No \(names)\n" + home.debugDescription)
            button.tap()
        }
        XCUIDevice.shared.press(.home)
        sleep(2)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2.5)
        press("Edit")
        press("Add Widget")
        let search = home.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 20), home.debugDescription)
        search.tap()
        search.typeText("Soup")
        let result = home.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH 'Soup of the Day' AND elementType IN %@",
                        [XCUIElement.ElementType.cell, .staticText, .button].map { NSNumber(value: $0.rawValue) })
        ).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 20), home.debugDescription)
        result.tap()
        sleep(2)
        press(" Add Widget", "Add Widget")
        sleep(2)
        press("Done")
        let start = home.buttons["Start"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 30), home.debugDescription)
        shot("widget-home", home.screenshot())
        start.tap()
        XCTAssertTrue(home.buttons["Done"].firstMatch.waitForExistence(timeout: 40), home.debugDescription)
        shot("widget-running", home.screenshot())

        app.launch()
        expectCurrent("Call the dentist")
        XCTAssertTrue(app.buttons["Done, into the pot"].waitForExistence(timeout: 10), app.debugDescription)
    }

    func testTheAddLinkOpensTheForm() throws {
        app.open(try XCTUnwrap(URL(string: "soupoftheday://add")))
        XCTAssertTrue(app.descendants(matching: .any)["titleField"].firstMatch.waitForExistence(timeout: 20), app.debugDescription)
    }

    /// Runs against the simulator's real Reminders data.
    func testRemindersAddEditCompleteUndo() {
        tap("Settings", timeout: 30)
        let connect = app.buttons["Connect Reminders"]
        if connect.waitForExistence(timeout: 10) {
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
        XCTAssertTrue(connect.waitForNonExistence(timeout: 15), app.debugDescription)
        sleep(2)
        shot("settings")
        tap("Close")

        let name = "Soup \(Int(Date().timeIntervalSince1970))"
        addTask(name)
        // Due today, so it outranks the simulator's own reminders.
        tap("Today")
        let saveTo = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Save to'")).firstMatch
        // Drag along the edge, so the drag can't land on a menu, and above the keyboard.
        for _ in 0..<4 where !(saveTo.exists && saveTo.isHittable) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.52))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.18)))
        }
        shot("saveto")
        XCTAssertTrue(saveTo.waitForExistence(timeout: 10), app.debugDescription)
        saveTo.tap()
        let list = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reminders: '")).firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 10), app.debugDescription)
        list.tap()
        tap("Save")
        expectCurrent(name)

        tap("All tasks")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch.tap()
        let title = app.descendants(matching: .any)["titleField"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 10), app.debugDescription)
        title.tap()
        title.typeText(" edited")
        tap("Save")
        let edited = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Finish' AND label CONTAINS 'edited' AND label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(edited.waitForExistence(timeout: 15), app.debugDescription)
        shot("reminders")

        // Forget everything here. Only Reminders still has it, which proves both directions work.
        app.terminate()
        app.launchArguments = ["-startEmpty"]
        app.launch()
        app.launchArguments = []
        tap("All tasks", timeout: 30)
        XCTAssertTrue(edited.waitForExistence(timeout: 20), app.debugDescription)
        edited.tap()
        XCTAssertTrue(edited.waitForNonExistence(timeout: 10))
        tap("Undo")
        XCTAssertTrue(edited.waitForExistence(timeout: 15))
        edited.tap()
        XCTAssertTrue(edited.waitForNonExistence(timeout: 10))
    }
}
