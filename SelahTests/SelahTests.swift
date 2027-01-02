import XCTest
@testable import Selah

@MainActor
final class SelahTests: XCTestCase {
    private var folder: URL!
    private let today = Day(year: 2027, month: 1, day: 1)

    override func setUp() async throws {
        AppLanguage.choose(.english)
        folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        AppLanguage.choose(nil)
    }

    private func journal() -> Journal { Journal(store: FileStore(name: "journal", folder: folder)) }

    func testAllPrayersAreComplete() {
        let library = AppContent.library
        XCTAssertEqual(library.today.count, 5)
        XCTAssertEqual(library.categories.map(\.topics.count), Array(repeating: 8, count: 6))
        XCTAssertEqual(library.categories.map(\.free), [true, false, false, false, false, false])
        for prayer in library.categories.flatMap(\.topics) {
            XCTAssertEqual(prayer.lines.first, PrayerText.opening(in: .english), prayer.title)
            XCTAssertEqual(prayer.lines.last, PrayerText.closing(in: .english), prayer.title)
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
                XCTAssertEqual(prayer["en"]?.first, PrayerText.opening(in: .english), "day \(index) \(stop)")
                XCTAssertEqual(prayer["en"]?.last, PrayerText.closing(in: .english), "day \(index) \(stop)")
                XCTAssertEqual(prayer["zh-Hans"]?.first, PrayerText.opening(in: .chinese), "day \(index) \(stop)")
                XCTAssertEqual(prayer["zh-Hans"]?.last, PrayerText.closing(in: .chinese), "day \(index) \(stop)")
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
        for name in ["copy", "questions", "prayers", "daily", "copy.zh-Hans", "prayers.zh-Hans", "interface.zh-Hans"] {
            let url = try XCTUnwrap(Bundle.main.url(forResource: name, withExtension: "json"))
            let text = try String(contentsOf: url, encoding: .utf8).lowercased()
            for word in ["demo", "preview", "browser", "演示", "预览", "浏览器"] { XCTAssertFalse(text.contains(word), "\(name): \(word)") }
        }
    }

    func testGeneratedPrayerIsSplitIntoSentences() async throws {
        let prayer = try await TemplatePrayerGenerator().prayer(for: " I rested. ", in: .english)
        XCTAssertEqual(PrayerText.lines(for: prayer, in: .english), [
            "Heavenly Father,", "I bring You this part of my day:", "“I rested.”",
            "Thank You for walking with me through it.",
            "Help me hold on to what was good and entrust what is unfinished to You tonight.",
            "In Jesus’ name, Amen.",
        ])
    }

    // MARK: Languages

    func testThePhonesFirstSupportedLanguageIsUsed() {
        XCTAssertEqual(AppLanguage.preferred(from: ["zh-Hans-US", "en-US"]), .chinese)
        XCTAssertEqual(AppLanguage.preferred(from: ["zh-Hant-TW", "en-US"]), .chinese)
        XCTAssertEqual(AppLanguage.preferred(from: ["es-US", "en-US", "zh-Hans-US"]), .english)
        XCTAssertEqual(AppLanguage.preferred(from: ["es-US"]), .english)
    }

    func testAChosenLanguageIsRemembered() {
        AppLanguage.choose(.chinese)
        XCTAssertEqual(AppLanguage.chosen, .chinese)
        XCTAssertEqual(tr("Settings"), "设置")
        AppLanguage.choose(nil)
        XCTAssertNil(AppLanguage.chosen)
    }

    func testTheChineseLibraryMatchesTheEnglish() {
        let english = AppContent.library(in: .english), chinese = AppContent.library(in: .chinese)
        XCTAssertEqual(english.today.map(\.id), chinese.today.map(\.id))
        XCTAssertEqual(english.categories.map(\.id), chinese.categories.map(\.id))
        XCTAssertEqual(english.categories.map(\.free), chinese.categories.map(\.free))
        XCTAssertEqual(english.categories.map(\.keep), chinese.categories.map(\.keep))
        for (one, other) in zip(english.categories, chinese.categories) {
            XCTAssertEqual(one.topics.map(\.id), other.topics.map(\.id))
            XCTAssertEqual(one.followUp == nil, other.followUp == nil, one.title)
            for prayer in other.topics {
                XCTAssertEqual(prayer.lines.first, PrayerText.opening(in: .chinese), prayer.title)
                XCTAssertEqual(prayer.lines.last, PrayerText.closing(in: .chinese), prayer.title)
                XCTAssertGreaterThan(prayer.lines.count, 3, prayer.title)
            }
        }
    }

    func testTheQuestionnaireIsTranslated() {
        AppLanguage.choose(.chinese)
        let questionnaire = AppContent.questionnaire
        let texts = questionnaire.steps.flatMap { [$0.title] + $0.options }
            + questionnaire.profile.flatMap { [$0.title] + ($0.options ?? []) }
        for text in texts where text != "App Store" { XCTAssertNotEqual(tr(text), text) }
    }

    func testChineseDatesAndSummary() throws {
        AppLanguage.choose(.chinese)
        XCTAssertEqual(today.formatted("MMMM d, yyyy"), "2027年1月1日")
        XCTAssertEqual(Month(today).title, "2027年1月")
        let (prayer, category) = try topic("interview")
        let journal = journal()
        let id = journal.keepOrContinue(prayer, in: category.id, on: today)
        XCTAssertEqual(Month(today).summary(of: journal.moments), "1月，你把 1 件重要的事带到神面前。")
        AppLanguage.choose(.english)
        XCTAssertEqual(journal.moment(id)?.localizedTitle, "Interview")
        XCTAssertEqual(journal.moment(id)?.lines, prayer.lines, "The prayer stays as it was prayed")
    }

    func testChinesePrayerIsSplitIntoSentences() async throws {
        let prayer = try await TemplatePrayerGenerator().prayer(for: "今天很累。但我休息了。", in: .chinese)
        XCTAssertEqual(PrayerText.lines(for: prayer, in: .chinese), [
            "亲爱的天父：", "我把今天的这一部分带到祢面前：", "“今天很累。", "但我休息了。”",
            "感谢祢陪我走过这一切。", "求祢帮助我记住其中的美好，今晚也把还没有完成的交托给祢。",
            "奉主耶稣基督的名祷告，阿们。",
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
        XCTAssertTrue(journal.attach(prayer: "Thank You.", in: .english, to: try XCTUnwrap(id)))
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
        XCTAssertTrue(journal.attach(prayer: "Thank You.", in: .english, to: id))
        journal.amen(title: "Today’s reflection", reflection: id, on: today)
        journal.deleteReflection(id)
        XCTAssertNil(journal.reflection(on: today))
        XCTAssertEqual(journal.prayers(in: Month(today)).count, 1)
        XCTAssertTrue(journal.usedReflectionPrayer(on: today))
        journal.clear(today: today)
        XCTAssertEqual(journal.prayers(in: Month(today)).count, 0)
        XCTAssertTrue(journal.usedReflectionPrayer(on: today))
    }

    // MARK: Important prayers

    private func topic(_ id: String) throws -> (prayer: Prayer, category: PrayerCategory) {
        let category = try XCTUnwrap(
            AppContent.library.categories.first { $0.topics.contains { $0.id == id } }, "No topic \(id)")
        return (category.topics.first { $0.id == id }!, category)
    }

    private func day(_ offset: Int) -> Day { Day(today.date.addingTimeInterval(Double(offset) * 86_400)) }

    func testOnlyImportantCategoriesAreKept() {
        XCTAssertEqual(AppContent.library.categories.map(\.keep), [nil, .offer, .always, .always, .always, .offer])
        for category in AppContent.library.categories where category.keep != nil {
            XCTAssertNotNil(category.followUp, category.title)
        }
    }

    func testEntriesFromEarlierVersionsStillLoad() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let old = #"[{"id":"6F1B2C52-3B0B-4B0B-9E5B-0D7C5E0A1B11","day":{"year":2027,"month":1,"day":1},"#
            + #""title":"Interview","note":"","pending":false,"generated":false}]"#
        try Data(old.utf8).write(to: folder.appending(path: "journal.json"))
        let journal = journal()
        XCTAssertEqual(journal.prayers(in: Month(today)).map(\.title), ["Interview"])
        XCTAssertTrue(journal.moments.isEmpty)
    }

    func testMomentSurvivesARestartWithEverythingWritten() throws {
        let (prayer, category) = try topic("interview")
        let first = journal()
        let id = first.keepOrContinue(prayer, in: category.id, on: today)
        XCTAssertTrue(first.setAbout("Thursday", of: id))
        XCTAssertTrue(first.setOutcome("I got the job.", of: id, on: day(4)))
        XCTAssertTrue(first.setOutcome("I got the job!", of: id, on: day(6)))
        let saved = try XCTUnwrap(journal().moment(id))
        XCTAssertEqual(saved.lines, prayer.lines)
        XCTAssertEqual(saved.about, "Thursday")
        XCTAssertEqual(saved.outcome, "I got the job!")
        XCTAssertEqual(saved.outcomeDay, day(4))
    }

    func testTheSameTopicContinuesItsCardUntilTheOutcomeIsWritten() throws {
        let (prayer, category) = try topic("surgery")
        let other = try topic("interview")
        let journal = journal()
        let id = journal.keepOrContinue(prayer, in: category.id, on: today)
        XCTAssertEqual(journal.keepOrContinue(prayer, in: category.id, on: day(2)), id)
        XCTAssertNotEqual(journal.keepOrContinue(other.prayer, in: other.category.id, on: day(2)), id)
        XCTAssertEqual(journal.moment(id)?.days, [today, day(2)])
        XCTAssertNotEqual(journal.keepOrContinue(prayer, in: category.id, on: day(33)), id)
        XCTAssertTrue(journal.setOutcome("Home again", of: id, on: day(33)))
        XCTAssertEqual(journal.moments.count, 3)
    }

    func testAPrayerAboutSomethingNewGetsItsOwnCard() throws {
        let (prayer, category) = try topic("interview")
        let journal = journal()
        let id = journal.keepOrContinue(prayer, in: category.id, on: today)
        XCTAssertEqual(journal.separateLastPrayer(of: id), id)
        _ = journal.setAbout("First company", of: id)
        _ = journal.keepOrContinue(prayer, in: category.id, on: day(1))
        let new = journal.separateLastPrayer(of: id)
        XCTAssertEqual(journal.moment(id)?.days, [today])
        XCTAssertEqual(journal.moment(new)?.days, [day(1)])
        XCTAssertEqual(journal.moment(new)?.about, "")
    }

    func testTheCardAsksWhatHappenedAfterAFewDays() throws {
        let (prayer, category) = try topic("interview")
        let journal = journal()
        let id = journal.keepOrContinue(prayer, in: category.id, on: today)
        func asks(_ offset: Int) -> Bool { journal.moment(id)!.asksForOutcome(on: day(offset)) }
        XCTAssertEqual([0, 2, 3, 30, 31].map(asks), [false, false, true, true, false])
        journal.prayAgain(id, on: day(3))
        XCTAssertEqual([3, 5, 6].map(asks), [false, false, true])
        _ = journal.setOutcome("It went well", of: id, on: day(6))
        XCTAssertFalse(asks(6))
        _ = journal.setOutcome("", of: id, on: day(7))
        XCTAssertTrue(asks(7))
        XCTAssertNil(journal.moment(id)?.outcomeDay)
    }

    func testMonthShowsItsCardsAndEarlierOnesThatAreWaiting() throws {
        let (prayer, category) = try topic("interview")
        let other = try topic("parents")
        let journal = journal()
        let december = Month(day(-3))
        let waiting = journal.keepOrContinue(prayer, in: category.id, on: day(-3))
        let recent = journal.keepOrContinue(other.prayer, in: other.category.id, on: today)
        func ids(_ month: Month, _ day: Day? = nil, today: Day) -> [UUID] {
            journal.moments(in: month, on: day, today: today).map(\.id)
        }
        XCTAssertEqual(ids(Month(today), today: today), [recent, waiting])
        XCTAssertEqual(ids(Month(today), today: day(-1)), [recent])
        XCTAssertEqual(ids(december, today: today), [waiting])
        XCTAssertEqual(ids(Month(today), today, today: today), [recent])
        XCTAssertEqual(ids(Month(today), day(5), today: today), [])
    }

    func testMonthlySummary() throws {
        let (prayer, category) = try topic("interview")
        let other = try topic("parents")
        let journal = journal()
        let month = Month(today)
        XCTAssertNil(month.summary(of: journal.moments))
        let id = journal.keepOrContinue(prayer, in: category.id, on: today)
        XCTAssertEqual(month.summary(of: journal.moments), "In January, you brought 1 important moment to God.")
        _ = journal.setOutcome("It went well", of: id, on: day(4))
        XCTAssertEqual(
            month.summary(of: journal.moments),
            "In January, you brought 1 important moment to God and wrote down what happened.")
        _ = journal.keepOrContinue(other.prayer, in: other.category.id, on: today)
        XCTAssertEqual(
            month.summary(of: journal.moments),
            "In January, you brought 2 important moments to God and wrote down what happened for 1 of them.")
        XCTAssertNil(month.adding(1).summary(of: journal.moments))
    }

    func testDeletingACardKeepsTheCountAndClearingRemovesCards() throws {
        let (prayer, category) = try topic("interview")
        let first = journal()
        first.amen(title: prayer.title, reflection: nil, on: today)
        first.deleteMoment(first.keepOrContinue(prayer, in: category.id, on: today))
        XCTAssertTrue(journal().moments.isEmpty)
        XCTAssertEqual(journal().prayers(in: Month(today)).count, 1)
        XCTAssertTrue(first.keep(prayer, in: category.id, about: "", on: today))
        XCTAssertEqual(journal().moments.count, 1)
        first.clear(today: today)
        XCTAssertTrue(journal().moments.isEmpty)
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
