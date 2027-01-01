import Observation

enum PlusPlan: CaseIterable {
    case yearly, monthly

    var name: String { self == .yearly ? "Yearly" : "Monthly" }
    var price: String { self == .yearly ? "$29.99 / year" : "$4.99 / month" }
    var note: String { self == .yearly ? "$2.50 monthly equivalent" : "Billed monthly" }
    var terms: String {
        let charge = self == .yearly
            ? "$29.99 at confirmation and every year" : "$4.99 at confirmation and every month"
        return "No trial. Your Apple Account will be charged \(charge) until canceled."
    }
}

/// Placeholder for App Store subscriptions.
///
/// TODO: replace with StoreKit 2 once the products exist in App Store Connect. Until then a
/// debug build unlocks Plus until the app restarts, and a release build can't unlock it at all.
@MainActor @Observable
final class PlusStore {
    struct Unavailable: Error {}

    private(set) var isActive = false

    func subscribe(to plan: PlusPlan) async throws {
        #if DEBUG
        isActive = true
        #else
        throw Unavailable()
        #endif
    }

    func end() { isActive = false }
}
