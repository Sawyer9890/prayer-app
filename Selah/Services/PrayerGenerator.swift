import Foundation

/// Turns a reflection into the body of a prayer, without the opening and closing lines.
protocol PrayerGenerator: Sendable {
    func prayer(for reflection: String) async throws -> String
}

/// The demo's fixed wording. The AI version will replace this with a call to our own
/// backend, so that the AI provider's key is never inside the app.
struct TemplatePrayerGenerator: PrayerGenerator {
    func prayer(for reflection: String) async throws -> String {
        """
        I bring You this part of my day:
        “\(reflection.trimmingCharacters(in: .whitespacesAndNewlines))”
        Thank You for walking with me through it. Help me hold on to what was good and entrust what is \
        unfinished to You tonight.
        """
    }
}
