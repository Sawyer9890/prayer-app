import Foundation
import Observation

/// Questionnaire and personal answers, kept on this device.
@MainActor @Observable
final class Profile {
    struct Stored: Codable {
        var answers: [String: [String]] = [:]
        var details: [String: String] = [:]
    }

    private var stored: Stored
    private let store: FileStore<Stored>
    private let questionnaire: Questionnaire

    init(store: FileStore<Stored> = FileStore(name: "profile"), questionnaire: Questionnaire = AppContent.questionnaire) {
        self.store = store
        self.questionnaire = questionnaire
        stored = store.load() ?? Stored()
    }

    func answers(for step: Questionnaire.Step) -> [String] { stored.answers[step.id] ?? [] }

    func toggle(_ option: String, for step: Questionnaire.Step) {
        let old = answers(for: step)
        if old.contains(option) {
            stored.answers[step.id] = old.filter { $0 != option }
        } else {
            stored.answers[step.id] = step.multiple ? old + [option] : [option]
        }
        save()
    }

    func detail(_ id: String) -> String { stored.details[id] ?? "" }

    func setDetail(_ value: String, for id: String) {
        stored.details[id] = value.trimmingCharacters(in: .whitespacesAndNewlines)
        save()
    }

    var hasAllDetails: Bool { questionnaire.profile.allSatisfy { !detail($0.id).isEmpty } }

    var isComplete: Bool { hasAllDetails && questionnaire.steps.allSatisfy { !answers(for: $0).isEmpty } }

    func clear() {
        stored = Stored()
        save()
    }

    private func save() { store.save(stored) }
}
