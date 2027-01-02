import XCTest
@testable import Selah

@MainActor
final class SelahTests: XCTestCase {
    private var folder: URL!
    private let today = Day(year: 2027, month: 1, day: 1)

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func journal() -> Journal { Journal(store: FileStore(name: "journal", folder: folder)) }

    func testAllPrayersAreComplete() {
        let library = AppContent.library
        XCTAssertEqual(library.today.count, 5)
        XCTAssertEqual(library.categories.map(\.topics.count), Array(repeating: 8, count: 6))
        XCTAssertEqual(library.categories.map(\.free), [true, false, false, false, false, false])
        for prayer in library.categories.flatMap(\.topics) {
            XCTAssertEqual(prayer.lines.first, PrayerText.opening, prayer.title)
            XCTAssertEqual(prayer.lines.last, PrayerText.closing, prayer.title)
            XCTAssertGreaterThan(prayer.lines.count, 3, prayer.title)
        }
    }

    func testEveryDayHasAPrayerForEveryStop() {
        let content = AppContent.daily
        XCTAssertEqual(content.daily.count, 30)
        XCTAssertTrue(content.isComplete(for: AppContent.library.today.map(\.id)))
        for (index, set) in content.daily.enumerated() {
            for (stop, prayer) in set {
                XCTAssertEqual(Set(prayer.keys), ["en", "zh-Hans"], "day \(index) \(stop)")
                XCTAssertEqual(prayer["en"]?.first, PrayerText.opening, "day \(index) \(stop)")
                XCTAssertEqual(prayer["en"]?.last, PrayerText.closing, "day \(index) \(stop)")
            }
        }
    }

    private func content(version: Int, _ mornings: [[String: [String]]]) -> DailyContent {
        DailyContent(version: version, daily: mornings.map { ["morning": $0] })
    }

    func testDailyPrayersChangeByDateAndRepeat() {
        let content = self.content(version: 1, [["en": ["A"], "zh-Hans": ["甲"]], ["en": ["B"]], ["en": ["C"]]])
        func line(_ year: Int, _ month: Int, _ day: Int, _ language: String = "en") -> String? {
            content.lines(on: Day(year: year, month: month, day: day), stop: "morning", language: language).first
        }
        XCTAssertEqual([line(2027, 1, 1), line(2027, 1, 2), line(2027, 1, 3), line(2027, 1, 4)], ["A", "B", "C", "A"])
        XCTAssertEqual(line(2026, 12, 31), "C")
        // Day 72 and 73, across the start of US daylight saving time.
        XCTAssertEqual([line(2027, 3, 14), line(2027, 3, 15)], ["A", "B"])
        XCTAssertEqual(line(2027, 1, 1, "zh-Hans"), "甲")
        XCTAssertEqual(line(2027, 1, 2, "zh-Hans"), "B", "falls back to English")
    }

    func testIncompleteDailyPrayersAreRejected() {
        let good = ["en": ["A", "B", "C"]]
        XCTAssertTrue(content(version: 1, [good]).isComplete(for: ["morning"]))
        XCTAssertFalse(content(version: 1, [good]).isComplete(for: ["morning", "midday"]))
        XCTAssertFalse(content(version: 1, [good, ["zh-Hans": ["A", "B", "C"]]]).isComplete(for: ["morning"]))
        XCTAssertFalse(content(version: 1, [["en": ["A", " ", "C"]]]).isComplete(for: ["morning"]))
        XCTAssertFalse(content(version: 1, []).isComplete(for: ["morning"]))
        XCTAssertFalse(content(version: 0, [good]).isComplete(for: ["morning"]))
    }

    func testNewerPrayersAreDownloadedOncePerDayAndKept() async throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakeServer.self]
        let store = FileStore<DailyContent>(name: "daily", folder: folder)
        func prayers() -> DailyPrayers {
            DailyPrayers(store: store, defaults: defaults, session: URLSession(configuration: configuration))
        }
        let bundled = AppContent.daily
        let daily = prayers()

        // A failed or broken download changes nothing, and the next one is still tried.
        FakeServer.reply = (404, Data())
        await daily.refresh()
        FakeServer.reply = (200, Data("{".utf8))
        await daily.refresh()
        XCTAssertEqual(daily.content.version, bundled.version)

        let newer = DailyContent(version: bundled.version + 1, daily: bundled.daily.reversed())
        FakeServer.reply = (200, try JSONEncoder().encode(newer))
        await daily.refresh()
        XCTAssertEqual(daily.content.version, newer.version)
        XCTAssertEqual(daily.content.daily, newer.daily)
        XCTAssertEqual(prayers().content.version, newer.version, "kept after a restart")

        // It already checked today.
        let newest = DailyContent(version: bundled.version + 2, daily: bundled.daily)
        FakeServer.reply = (200, try JSONEncoder().encode(newest))
        await daily.refresh()
        XCTAssertEqual(daily.content.version, newer.version)
    }

    func testCopyHasNoDemoWording() throws {
        for name in ["copy", "questions", "prayers", "daily"] {
            let url = try XCTUnwrap(Bundle.main.url(forResource: name, withExtension: "json"))
            let text = try String(contentsOf: url, encoding: .utf8).lowercased()
            for word in ["demo", "preview", "browser"] { XCTAssertFalse(text.contains(word), "\(name): \(word)") }
        }
    }

    func testGeneratedPrayerIsSplitIntoSentences() async throws {
        let prayer = try await TemplatePrayerGenerator().prayer(for: " I rested. ")
        XCTAssertEqual(PrayerText.lines(for: prayer), [
            "Heavenly Father,", "I bring You this part of my day:", "“I rested.”",
            "Thank You for walking with me through it.",
            "Help me hold on to what was good and entrust what is unfinished to You tonight.",
            "In Jesus’ name, Amen.",
        ])
    }

    func testTimeOfDay() {
        let expected = [0: 4, 4: 4, 5: 0, 10: 0, 11: 1, 13: 1, 14: 2, 16: 2, 17: 3, 20: 3, 21: 4, 23: 4]
        for (hour, stop) in expected { XCTAssertEqual(TimeOfDay.stop(atHour: hour), stop, "hour \(hour)") }
    }

    func testMonth() {
        let january = Month(today)
        XCTAssertEqual(january.title, "January 2027")
        XCTAssertEqual(january.leadingBlanks, 5)
        XCTAssertEqual(january.days.count, 31)
        XCTAssertEqual(january.adding(-1).title, "December 2026")
        XCTAssertEqual(january.adding(13).title, "February 2028")
        XCTAssertEqual(january.adding(13).days.count, 29)
    }

    func testOnlyTheFirstAmenOfTheDayIsFirst() {
        let journal = journal()
        XCTAssertTrue(journal.amen(title: "Morning", reflection: nil, on: today))
        XCTAssertFalse(journal.amen(title: "Midday", reflection: nil, on: today))
        XCTAssertEqual(journal.prayers(in: Month(today)).count, 2)
    }

    func testReflectionCountsOnlyOncePrayed() throws {
        let journal = journal()
        let id = journal.write("A long walk", to: nil, on: today).id
        XCTAssertEqual(journal.write("A long walk home", to: id, on: today).id, id)
        XCTAssertEqual(journal.entries.count, 1)
        XCTAssertFalse(journal.hasPrayed(on: today))
        XCTAssertTrue(journal.attach(prayer: "Thank You.", to: try XCTUnwrap(id)))
        XCTAssertTrue(journal.amen(title: "Today’s reflection", reflection: id, on: today))
        XCTAssertEqual(journal.entries.count, 1)
        XCTAssertEqual(journal.prayers(in: Month(today)).count, 1)
    }

    func testErasingAnUnprayedReflectionRemovesIt() {
        let journal = journal()
        let id = journal.write("Hello", to: nil, on: today).id
        XCTAssertNil(journal.write("  ", to: id, on: today).id)
        XCTAssertTrue(journal.entries.isEmpty)
    }

    func testDeletingOrClearingDoesNotAllowASecondReflectionPrayer() throws {
        let journal = journal()
        let id = try XCTUnwrap(journal.write("Hello", to: nil, on: today).id)
        XCTAssertTrue(journal.attach(prayer: "Thank You.", to: id))
        journal.amen(title: "Today’s reflection", reflection: id, on: today)
        journal.deleteReflection(id)
        XCTAssertNil(journal.reflection(on: today))
        XCTAssertEqual(journal.prayers(in: Month(today)).count, 1)
        XCTAssertTrue(journal.usedReflectionPrayer(on: today))
        journal.clear(today: today)
        XCTAssertEqual(journal.prayers(in: Month(today)).count, 0)
        XCTAssertTrue(journal.usedReflectionPrayer(on: today))
    }

    func testJournalAndProfileSurviveARestart() {
        journal().amen(title: "Morning", reflection: nil, on: today)
        XCTAssertEqual(journal().entries.map(\.title), ["Morning"])

        let store = FileStore<Profile.Stored>(name: "profile", folder: folder)
        let profile = Profile(store: store)
        XCTAssertFalse(profile.isComplete)
        for step in AppContent.questionnaire.steps { profile.toggle(step.options[0], for: step) }
        for field in AppContent.questionnaire.profile { profile.setDetail("Prefer not to say", for: field.id) }
        XCTAssertTrue(Profile(store: store).isComplete)
    }

    func testUnreadableFileIsKept() throws {
        let store = FileStore<[JournalEntry]>(name: "journal", folder: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.url)
        XCTAssertNil(store.load())
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.url.path + ".unreadable"))
    }

    func testIconPathsStayInsideTheirBoxes() {
        let bounds = SVGPath("M2 2h20v10l-20 10Zm4 4q2 0 2 2").bounds
        XCTAssertEqual(bounds, CGRect(x: 2, y: 2, width: 20, height: 20))
    }

    func testBubblesStayInsideTheField() {
        let size = CGSize(width: 350, height: 590)
        let physics = BubblePhysics(size: size, count: 8)
        for _ in 0..<5000 { physics.step(1) }
        let now = Date()
        for center in physics.centers(at: now) {
            XCTAssertTrue((-1...size.width + 1).contains(center.x) && (-1...size.height + 1).contains(center.y))
        }
    }
}

/// Answers every request with `reply`, so tests never use the network.
private final class FakeServer: URLProtocol {
    nonisolated(unsafe) static var reply = (status: 200, body: Data())

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let response = HTTPURLResponse(
            url: request.url!, statusCode: Self.reply.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.reply.body)
        client?.urlProtocolDidFinishLoading(self)
    }
}
