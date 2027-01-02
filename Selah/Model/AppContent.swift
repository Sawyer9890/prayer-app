import Foundation

struct Prayer: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let lines: [String]
}

struct PrayerCategory: Decodable, Identifiable, Hashable {
    enum Keep: String, Decodable {
        case always
        /// Asks after the Amen.
        case offer
    }

    let id: String
    let title: String
    let free: Bool
    /// Whether its prayers get a card in Journey. `nil` means they are only counted.
    let keep: Keep?
    /// What the card asks a few days later.
    let followUp: String?
    let topics: [Prayer]
}

struct PrayerLibrary: Decodable {
    struct Reflection: Decodable {
        let title: String
        let subtitle: String
    }

    /// A time of day on the Today screen.
    struct Stop: Decodable {
        let id: String
        let title: String
        let subtitle: String
    }

    let today: [Stop]
    /// One set of prayers per day, keyed by stop. The sets repeat from the start when they run out.
    let daily: [[String: [String]]]
    let reflection: Reflection
    let categories: [PrayerCategory]

    /// The prayers for a date. They depend on nothing else, so everyone gets the same ones that day.
    func prayers(on day: Day) -> [Prayer] {
        let count = daily.count
        let set = daily[(day.number % count + count) % count]
        return today.map { Prayer(id: $0.id, title: $0.title, lines: set[$0.id] ?? []) }
    }
}

struct Questionnaire: Decodable {
    struct Step: Decodable, Identifiable {
        let id: String
        let title: String
        let multiple: Bool
        let options: [String]
    }

    struct ProfileField: Decodable, Identifiable {
        let id: String
        let title: String
        /// `nil` means the answer is typed in, which today is only the country.
        let options: [String]?
    }

    let steps: [Step]
    let profile: [ProfileField]
}

struct Copy: Decodable {
    struct Welcome: Decodable { let title, body, action: String }
    struct Questions: Decodable { let multipleHint, storageHint, profileTitle, profileHint: String }
    struct Section: Decodable { let title, body: String }
    struct Companion: Decodable {
        let title: String
        let sections: [Section]
        let action: String
    }
    struct Settings: Decodable { let about, privacy: String }
    struct Benefit: Decodable {
        let title: String
        let free: Bool
    }
    struct Plus: Decodable {
        let benefits: [Benefit]
        let termsTitle, cancellation: String
    }

    let welcome: Welcome
    let questionnaire: Questions
    let blessing: String
    let companion: Companion
    let settings: Settings
    let plus: Plus
}

/// Everything the app says, loaded once from the JSON files in `Selah/Content`.
enum AppContent {
    static let library: PrayerLibrary = load("prayers")
    static let questionnaire: Questionnaire = load("questions")
    static let copy: Copy = load("copy")

    private static func load<T: Decodable>(_ name: String) -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            fatalError("\(name).json is missing from the app bundle")
        }
        do {
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        } catch {
            fatalError("\(name).json is invalid: \(error)")
        }
    }
}

enum PrayerText {
    static let opening = "Heavenly Father,"
    static let closing = "In Jesus’ name, Amen."

    /// Splits text into the sentences that are highlighted and read aloud one at a time.
    static func sentences(in text: String) -> [String] {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"(?<=[.!?])\s+|\n+"#, with: "\u{1F}", options: .regularExpression)
            .split(separator: "\u{1F}")
            .map(String.init)
    }

    static func lines(for body: String) -> [String] {
        [opening] + sentences(in: body) + [closing]
    }
}
