import Foundation

/// The languages the app is written in.
enum AppLanguage: String, CaseIterable, Codable {
    case english = "en"
    case chinese = "zh-Hans"

    /// iOS keeps an app's own language under this key, and its Settings app writes the same one.
    private static let key = "AppleLanguages"

    /// The language on screen. Change it with `AppModel.choose(_:)`, which also redraws the app.
    private(set) static var current = preferred(from: UserDefaults.standard.stringArray(forKey: key) ?? [])

    /// What the user chose for this app, or `nil` while it follows the phone.
    static var chosen: AppLanguage? {
        guard let id = Bundle.main.bundleIdentifier,
            let codes = UserDefaults.standard.persistentDomain(forName: id)?[key] as? [String]
        else { return nil }
        return preferred(from: codes)
    }

    static func choose(_ language: AppLanguage?) {
        if let language {
            UserDefaults.standard.set([language.rawValue], forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
        current = language ?? preferred(from: UserDefaults.standard.stringArray(forKey: key) ?? [])
    }

    /// The first language in the user's order that the app has. Every kind of Chinese gets the Simplified text.
    static func preferred(from codes: [String]) -> AppLanguage {
        for code in codes {
            if code.hasPrefix("zh") { return .chinese }
            if code.hasPrefix("en") { return .english }
        }
        return .english
    }

    /// The language a sentence is written in, for choosing a voice.
    static func of(_ text: String) -> AppLanguage {
        text.range(of: #"\p{Han}"#, options: .regularExpression) == nil ? .english : .chinese
    }

    /// Its name in the language itself.
    var name: String { self == .english ? "English" : "简体中文" }

    /// For dates. The app's text doesn't follow the phone's region, so neither do they.
    var locale: Locale { Locale(identifier: self == .english ? "en_US_POSIX" : "zh_Hans_CN") }

    /// For reading aloud and dictation.
    var speech: String { self == .english ? "en-US" : "zh-CN" }

    /// What goes between two sentences on the same line.
    var sentenceSpace: String { self == .english ? " " : "" }
}

/// Text in the current language. The English is written in the code, and its translation is in
/// `interface.zh-Hans.json`. Values fill the `%@` placeholders.
func tr(_ english: String, _ values: Any...) -> String {
    let text = AppContent.translation(of: english)
    return values.isEmpty ? text : String(format: text, arguments: values.map { "\($0)" as NSString })
}
