import Foundation
import Observation

/// The contents of `daily.json`: one set of prayers per day, in every language the app speaks.
struct DailyContent: Codable {
    /// Goes up with every change. The phone keeps whichever copy has the highest version.
    let version: Int
    /// Each set is keyed by stop, then by language code. The sets repeat from the start when they run out.
    let daily: [[String: [String: [String]]]]

    static let fallbackLanguage = "en"

    /// The lines for a date. They depend on nothing else, so everyone gets the same ones that day.
    func lines(on day: Day, stop: String, language: String) -> [String] {
        let count = daily.count
        let prayer = daily[(day.number % count + count) % count][stop] ?? [:]
        return prayer[language] ?? prayer[Self.fallbackLanguage] ?? []
    }

    /// Whether every day has a prayer for every stop. Anything less is never shown.
    func isComplete(for stops: [String]) -> Bool {
        version > 0 && !daily.isEmpty && daily.allSatisfy { set in
            stops.allSatisfy { stop in
                guard let prayer = set[stop], prayer[Self.fallbackLanguage] != nil else { return false }
                return prayer.values.allSatisfy { lines in
                    lines.count > 2 && lines.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                }
            }
        }
    }
}

/// Today's prayers. They ship with the app, and once a day it looks for a newer set online.
@MainActor @Observable
final class DailyPrayers {
    /// Published from `Selah/Content/daily.json` on `main` by `.github/workflows/daily-prayers.yml`.
    /// Installed copies of the app keep asking for this address, so it must not change.
    nonisolated static let address = URL(string: "https://sawyer9890.github.io/prayer-app/daily.json")!

    private(set) var content: DailyContent

    private let address: URL
    private let store: FileStore<DailyContent>
    private let defaults: UserDefaults
    private let session: URLSession
    private var isChecking = false

    private static let lastCheckKey = "dailyPrayersLastCheck"
    private static let sizeLimit = 5_000_000

    init(
        address: URL = DailyPrayers.address,
        store: FileStore<DailyContent> = FileStore(name: "daily"),
        defaults: UserDefaults = .standard,
        session: URLSession = URLSession(configuration: .ephemeral)
    ) {
        self.address = address
        self.store = store
        self.defaults = defaults
        self.session = session
        let bundled = AppContent.daily
        // An app update can bring newer prayers than the ones downloaded earlier.
        if let saved = store.load(), saved.version > bundled.version, saved.isComplete(for: Self.stops) {
            content = saved
        } else {
            content = bundled
        }
    }

    private static var stops: [String] { AppContent.library.today.map(\.id) }

    func prayers(on day: Day, language: String = DailyContent.fallbackLanguage) -> [Prayer] {
        AppContent.library.today.map {
            Prayer(id: $0.id, title: $0.title, lines: content.lines(on: day, stop: $0.id, language: language))
        }
    }

    /// Looks for newer prayers, at most once a day. If anything is wrong, the current ones stay
    /// and the next time the app opens it tries again.
    func refresh() async {
        let today = Day().number
        guard !isChecking, defaults.object(forKey: Self.lastCheckKey) as? Int != today else { return }
        isChecking = true
        defer { isChecking = false }

        let request = URLRequest(url: address, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              data.count < Self.sizeLimit,
              let latest = try? JSONDecoder().decode(DailyContent.self, from: data),
              latest.isComplete(for: Self.stops)
        else { return }
        defaults.set(today, forKey: Self.lastCheckKey)

        guard latest.version > content.version else { return }
        store.save(latest)
        content = latest
    }
}
