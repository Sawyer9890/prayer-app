import XCTest

/// Walks through the app like a new user and keeps a screenshot of every screen.
@MainActor
final class SelahUITests: XCTestCase {
    private var app: XCUIApplication!
    /// How long a screen may take to appear. Shared build machines can be several times slower than a phone.
    private let patience: TimeInterval = 30
    /// The tests find buttons by their English names, whatever the simulator's language is.
    private let english = ["-AppleLanguages", "(en)"]

    override func setUp() async throws {
        app = XCUIApplication()
        continueAfterFailure = false
        app.launchArguments = english + ["-resetData"]
        app.launch()
    }

    override func tearDown() async throws {
        if let run = testRun, run.totalFailureCount > 0 { shot("failed-\(run.test.name)") }
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[label].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: patience), "No button “\(label)”", file: file, line: line)
        button.tap()
    }

    private func see(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            app.staticTexts[text].firstMatch.waitForExistence(timeout: patience), "No text “\(text)”", file: file, line: line)
    }

    private func tapCenter() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.48)).tap()
    }

    func testWholeApp() {
        // First launch
        XCTAssertTrue(app.buttons["Get started"].waitForExistence(timeout: patience))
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
        XCTAssertTrue(app.buttons["Begin praying"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 3.5)
        shot("05-companion")
        tap("Begin praying")

        // Today, and the first Amen
        XCTAssertTrue(app.buttons["Today"].waitForExistence(timeout: patience))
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
        XCTAssertTrue(app.buttons["Amen"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 1)
        shot("07-prayer-free")
        tap("Amen")
        XCTAssertTrue(app.buttons["litDay"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 2)
        shot("08-journey")

        // Explore, a locked prayer, and Plus
        tap("Explore")
        see("Prayers for every season")
        shot("09-explore")
        tap("Emotions")
        XCTAssertTrue(app.buttons["Hope"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 1.5)
        shot("10-bubbles")
        tap("Hope")
        see("Selah Plus")
        Thread.sleep(forTimeInterval: 0.6)
        shot("11-plus")
        tap("Get yearly Plus")
        XCTAssertTrue(app.buttons["Play prayer"].waitForExistence(timeout: patience))
        tap("Play prayer")
        see("Listening")
        Thread.sleep(forTimeInterval: 1)
        shot("12-prayer-reading")
        tap("Pause prayer")
        see("Paused · resumes from this sentence")
        tap("Go back")
        XCTAssertTrue(app.buttons["Hope"].waitForExistence(timeout: patience))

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
        XCTAssertTrue(editor.waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 0.6)
        shot("14-reflect")
        editor.tap()
        editor.typeText("I walked home in the rain and called my sister.")
        shot("15-reflect-typing")
        tap("Turn today into a prayer")
        XCTAssertTrue(app.buttons["Amen"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 1)
        shot("16-reflection-prayer")
        tap("Amen")
        XCTAssertTrue(app.buttons["Journey"].waitForExistence(timeout: patience))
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
        app.launchArguments = english
        app.launch()
        tap("Journey")
        XCTAssertTrue(app.buttons["litDay"].waitForExistence(timeout: patience))
    }

    private func finishOnboarding() {
        tap("Get started")
        for answer in ["Church", "Once a day", "At home", "Finding the words"] {
            tap(answer)
            tap("Continue")
        }
        see("A little about you")
        for field in ["gender", "age", "faith", "country"] { tap("\(field).Prefer not to say") }
        tap("Finish")
        XCTAssertTrue(app.buttons["Begin praying"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 3.5)
        tap("Begin praying")
        XCTAssertTrue(app.buttons["Explore"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 1)
    }

    private func card(_ text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func write(_ text: String) {
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 0.6)
        editor.tap()
        editor.typeText(text)
    }

    /// Opens a topic in Explore and prays it.
    private func pray(_ topic: String, in category: String) {
        tap("Explore")
        see("Prayers for every season")
        tap(category)
        XCTAssertTrue(app.buttons[topic].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 1)
        tap(topic)
        let plus = app.buttons["Get yearly Plus"]
        if !app.buttons["Amen"].waitForExistence(timeout: 4), plus.exists { plus.tap() }
        tap("Amen")
    }

    func testTabDiagnostic() {
        continueAfterFailure = true
        finishOnboarding()
        pray("Interview", in: "Life Moments")
        tap("Skip")
        var misses = 0
        for round in 1...20 {
            let typed = round % 3 != 0
            if typed {
                pray("Interview", in: "Life Moments")
                tap("This is about something new")
                XCTAssertTrue(app.buttons["This is about something new"].waitForNonExistence(timeout: 5))
                write("Second company")
                tap("Save")
                XCTAssertTrue(app.buttons["Interview"].waitForExistence(timeout: patience))
            } else {
                tap("Explore")
                tap("Life Moments")
                XCTAssertTrue(app.buttons["Interview"].waitForExistence(timeout: patience))
            }
            tap("Journey")
            if !app.buttons["litDay"].waitForExistence(timeout: 6) {
                misses += 1
                print("MISS round \(round) typed \(typed)")
                shot("miss-\(round)")
                print(app.debugDescription)
                tap("Journey")
                print("SECOND TAP \(app.buttons["litDay"].waitForExistence(timeout: 6))")
            } else { print("HIT round \(round) typed \(typed)") }
        }
        XCTAssertEqual(misses, 0)
    }

    func testImportantPrayers() {
        finishOnboarding()

        // An important prayer is kept, with a note
        pray("Interview", in: "Life Moments")
        see("What was this prayer for?")
        XCTAssertFalse(app.buttons["Save"].isEnabled)
        Thread.sleep(forTimeInterval: 1)
        shot("21-keep-prayer")
        write("Interview on Thursday at ten")
        tap("Save")
        XCTAssertTrue(app.buttons["litDay"].waitForExistence(timeout: patience))
        XCTAssertTrue(card("Interview on Thursday at ten").waitForExistence(timeout: patience))
        XCTAssertFalse(card("What has happened since?").exists)
        app.swipeUp()
        Thread.sleep(forTimeInterval: 1)
        shot("22-journey-card")

        // An everyday prayer is only counted
        pray("Before meals", in: "Everyday")
        XCTAssertTrue(app.buttons["Before meals"].waitForExistence(timeout: patience))
        XCTAssertFalse(app.buttons["Skip"].exists)

        // Emotions ask first
        pray("Gratitude", in: "Emotions")
        see("Keep this prayer?")
        Thread.sleep(forTimeInterval: 1)
        shot("23-keep-offer")
        tap("Not now")
        pray("Hope", in: "Emotions")
        see("Keep this prayer?")
        tap("Keep in Journey")
        XCTAssertTrue(app.buttons["Hope"].waitForExistence(timeout: patience))

        // The same topic continues its card, unless it is about something new
        pray("Interview", in: "Life Moments")
        XCTAssertTrue(app.buttons["This is about something new"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 1)
        shot("24-continue-card")
        tap("This is about something new")
        XCTAssertTrue(app.buttons["This is about something new"].waitForNonExistence(timeout: 5))
        write("Second company")
        tap("Save")
        XCTAssertTrue(app.buttons["Interview"].waitForExistence(timeout: patience))
        tap("Journey")
        for text in ["Interview on Thursday at ten", "Second company", "Hope"] {
            XCTAssertTrue(card(text).waitForExistence(timeout: patience), text)
        }
        XCTAssertFalse(card("Gratitude").exists)
        XCTAssertFalse(card("Before meals").exists)
        let summary = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS 'you brought 3 important moments to God.'")).firstMatch
        XCTAssertTrue(summary.exists)
        XCTAssertTrue(app.staticTexts["5"].exists || app.otherElements["5, Prayers"].exists, "All five prayers count")

        // A few days later the card asks what happened
        app.terminate()
        app.launchArguments = english + ["-ageMoments"]
        app.launch()
        tap("Journey")
        XCTAssertTrue(card("What has happened since?").waitForExistence(timeout: patience))
        app.swipeUp()
        Thread.sleep(forTimeInterval: 1)
        shot("25-journey-question")
        card("Interview on Thursday at ten").tap()
        XCTAssertTrue(app.buttons["Write it down"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 1)
        shot("26-card")
        tap("Write it down")
        write("They called back. I start in February.")
        shot("27-write-outcome")
        tap("Save")
        see("They called back. I start in February.")

        // Praying it again returns to the card, which keeps count
        tap("Pray again")
        tap("Amen")
        XCTAssertTrue(app.buttons["Pray again"].waitForExistence(timeout: patience))
        XCTAssertTrue(app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH 'Prayed 2 times'")).firstMatch.exists)
        app.swipeUp()
        Thread.sleep(forTimeInterval: 1)
        shot("28-card-outcome")

        // Everything is still there after a restart, and a card can be deleted
        app.terminate()
        app.launchArguments = english
        app.launch()
        tap("Journey")
        XCTAssertTrue(card("They called back. I start in February.").waitForExistence(timeout: patience))
        app.swipeUp()
        Thread.sleep(forTimeInterval: 1)
        shot("29-journey-outcome")
        card("Second company").tap()
        tap("Delete this card")
        see("Delete this card?")
        tap("Delete")
        XCTAssertTrue(card("Second company").waitForNonExistence(timeout: 5))
        XCTAssertTrue(card("They called back. I start in February.").waitForExistence(timeout: patience))
    }

    func testChinese() {
        // A Chinese phone starts in Chinese
        app.terminate()
        app.launchArguments = ["-resetData", "-AppleLanguages", "(zh-Hans)"]
        app.launch()
        XCTAssertTrue(app.buttons["开始使用"].waitForExistence(timeout: patience))
        shot("30-zh-welcome")
        tap("开始使用")
        for answer in ["教会", "每天一次", "家里", "不知道说什么"] {
            tap(answer)
            if answer == "不知道说什么" { shot("31-zh-question") }
            tap("继续")
        }
        see("简单介绍一下你自己")
        for field in ["gender", "age", "faith", "country"] { tap("\(field).Prefer not to say") }
        shot("32-zh-about-you")
        tap("完成")
        XCTAssertTrue(app.buttons["开始祷告"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 3.5)
        shot("33-zh-companion")
        tap("开始祷告")
        XCTAssertTrue(app.buttons["今日"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 1)
        shot("34-zh-today")

        // An important prayer and its card
        tap("探索")
        see("每个时刻的祷告")
        shot("35-zh-explore")
        tap("人生时刻")
        XCTAssertTrue(app.buttons["面试"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 1.5)
        shot("36-zh-bubbles")
        tap("面试")
        XCTAssertTrue(app.buttons["订阅年付 Plus"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 0.6)
        shot("37-zh-plus")
        tap("订阅年付 Plus")
        XCTAssertTrue(app.buttons["阿们"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 1)
        shot("38-zh-prayer")
        tap("阿们")
        see("这篇祷告是为了什么事？")
        tap("跳过")
        XCTAssertTrue(app.buttons["litDay"].waitForExistence(timeout: patience))
        Thread.sleep(forTimeInterval: 2)
        shot("39-zh-journey")
        card("面试").tap()
        see("为了什么事")
        shot("40-zh-card")
        tap("返回")

        // Switching to English and back changes the whole app, and the answers stay selected
        tap("设置")
        Thread.sleep(forTimeInterval: 1)
        shot("41-zh-settings")
        card("语言").tap()
        XCTAssertTrue(app.buttons["language.en"].waitForExistence(timeout: patience))
        shot("42-zh-language")
        tap("language.en")
        see("Settings")
        XCTAssertTrue(app.buttons["Today"].exists)
        tap("Journey")
        XCTAssertTrue(card("Interview").waitForExistence(timeout: patience))

        // The choice is kept when the app restarts, on an English phone too
        tap("Settings")
        card("Language").tap()
        tap("language.zh-Hans")
        see("设置")
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["今日"].waitForExistence(timeout: patience))
        tap("历程")
        tap("设置")
        card("语言").tap()
        tap("language.phone")
    }
}
