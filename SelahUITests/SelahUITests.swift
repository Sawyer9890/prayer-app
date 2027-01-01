import XCTest

/// Walks through the app like a new user and keeps a screenshot of every screen.
@MainActor
final class SelahUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        app = XCUIApplication()
        continueAfterFailure = false
        app.launchArguments = ["-resetData"]
        app.launch()
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        // The log keeps the layout too, for when the picture can't be opened.
        let window = app.windows.firstMatch.frame
        let items = app.buttons.allElementsBoundByIndex + app.staticTexts.allElementsBoundByIndex
        let layout = items.filter { $0.frame.intersects(window) }.map { item in
            let f = item.frame
            return "\(item.label.prefix(30)) [\(Int(f.minX)),\(Int(f.minY)) \(Int(f.width))x\(Int(f.height))]"
        }
        print("LAYOUT \(name) | " + layout.joined(separator: " | "))
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[label].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 8), "No button “\(label)”", file: file, line: line)
        if !button.isHittable {
            shot("blocked-\(label)")
            print("BLOCKED \(label)\n\(app.debugDescription)")
        }
        button.tap()
    }

    private func see(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            app.staticTexts[text].firstMatch.waitForExistence(timeout: 8), "No text “\(text)”", file: file, line: line)
    }

    private func tapCenter() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.48)).tap()
    }

    func testWholeApp() {
        // First launch
        XCTAssertTrue(app.buttons["Get started"].waitForExistence(timeout: 15))
        shot("01-welcome")
        tap("Get started")
        see("How did you find Selah?")
        XCTAssertFalse(app.buttons["Continue"].isEnabled)
        tap("Church")
        shot("02-question")
        tap("Continue")
        tap("Once a day")
        tap("Continue")
        tap("At home")
        tap("Outdoors")
        tap("Continue")
        tap("Finding the words")
        tap("Continue")
        see("A little about you")
        for field in ["gender", "age", "faith", "country"] { tap("\(field).Prefer not to say") }
        shot("03-about-you")
        tap("Finish")
        Thread.sleep(forTimeInterval: 1.1)
        shot("04-blessing")
        XCTAssertTrue(app.buttons["Begin praying"].waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 3.5)
        shot("05-companion")
        tap("Begin praying")

        // Today, and the first Amen
        XCTAssertTrue(app.buttons["Today"].waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1)
        tap("Explore")
        see("Prayers for every season")
        tap("Today")
        Thread.sleep(forTimeInterval: 1)
        shot("06-today")
        // It opens on the prayer for the current time. The simulator shares this Mac's clock.
        let hour = Calendar.current.component(.hour, from: .now)
        let expected = switch hour {
        case 5..<11: "Morning"
        case 11..<14: "Midday"
        case 14..<17: "Afternoon"
        case 17..<21: "Evening"
        default: "Bedtime"
        }
        let stop = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", expected)).firstMatch
        XCTAssertEqual(stop.frame.midY, app.windows.firstMatch.frame.midY, accuracy: 60)
        tapCenter()
        XCTAssertTrue(app.buttons["Amen"].waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1)
        shot("07-prayer-free")
        tap("Amen")
        XCTAssertTrue(app.buttons["litDay"].waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 2)
        shot("08-journey")

        // Explore, a locked prayer, and Plus
        tap("Explore")
        see("Prayers for every season")
        shot("09-explore")
        tap("Emotions")
        XCTAssertTrue(app.buttons["Hope"].waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1.5)
        shot("10-bubbles")
        tap("Hope")
        see("Selah Plus")
        Thread.sleep(forTimeInterval: 0.6)
        shot("11-plus")
        tap("Get yearly Plus")
        XCTAssertTrue(app.buttons["Play prayer"].waitForExistence(timeout: 8))
        tap("Play prayer")
        see("Listening")
        Thread.sleep(forTimeInterval: 1)
        shot("12-prayer-reading")
        tap("Pause prayer")
        see("Paused · resumes from this sentence")
        tap("Go back")
        XCTAssertTrue(app.buttons["Hope"].waitForExistence(timeout: 8))

        // The daily reflection
        tap("Today")
        let reflection = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'What happened'")).firstMatch
        let middle = app.windows.firstMatch.frame.midY
        for _ in 0..<6 where abs(reflection.frame.midY - middle) > 60 {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertEqual(reflection.frame.midY, middle, accuracy: 60)
        shot("13-today-reflection")
        tapCenter()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 0.6)
        shot("14-reflect")
        editor.tap()
        editor.typeText("I walked home in the rain and called my sister.")
        shot("15-reflect-typing")
        tap("Turn today into a prayer")
        XCTAssertTrue(app.buttons["Amen"].waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1)
        shot("16-reflection-prayer")
        tap("Amen")
        XCTAssertTrue(app.buttons["Journey"].waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 2.2)
        tap("Journey")
        see("Daily reflections")
        app.swipeUp()
        shot("17-journey-reflection")
        tap("Delete reflection")
        see("Delete reflection and prayer?")
        shot("18-delete")
        tap("Delete")
        XCTAssertTrue(app.buttons["Delete reflection"].waitForNonExistence(timeout: 5))

        // Settings
        app.swipeDown()
        tap("Settings")
        tap("About Selah")
        shot("19-settings")
        tap("Personal info")
        see("Country")
        shot("20-personal-info")

        // Nothing is lost when the app restarts
        app.terminate()
        app.launchArguments = []
        app.launch()
        tap("Journey")
        XCTAssertTrue(app.buttons["litDay"].waitForExistence(timeout: 8))
    }
}
