import Foundation

/// Turns a reflection into the body of a prayer, without the opening and closing lines.
protocol PrayerGenerator: Sendable {
    func prayer(for reflection: String, in language: AppLanguage) async throws -> String
}

/// The demo's fixed wording. The AI version will replace this with a call to our own
/// backend, so that the AI provider's key is never inside the app.
struct TemplatePrayerGenerator: PrayerGenerator {
    func prayer(for reflection: String, in language: AppLanguage) async throws -> String {
        let reflection = reflection.trimmingCharacters(in: .whitespacesAndNewlines)
        guard language == .english else {
            return """
                我把今天的这一部分带到祢面前：
                “\(reflection)”
                感谢祢陪我走过这一切。求祢帮助我记住其中的美好，今晚也把还没有完成的交托给祢。
                """
        }
        return """
        I bring You this part of my day:
        “\(reflection)”
        Thank You for walking with me through it. Help me hold on to what was good and entrust what is \
        unfinished to You tonight.
        """
    }
}
