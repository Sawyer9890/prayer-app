import Observation

enum PlusPlan: CaseIterable {
    case yearly, monthly

    var name: String { tr(self == .yearly ? "Yearly" : "Monthly") }
    var price: String { tr(self == .yearly ? "$29.99 / year" : "$4.99 / month") }
    var note: String { tr(self == .yearly ? "$2.50 monthly equivalent" : "Billed monthly") }
    var action: String { tr(self == .yearly ? "Get yearly Plus" : "Get monthly Plus") }
    var terms: String {
        tr(self == .yearly
            ? "No trial. Your Apple Account will be charged $29.99 at confirmation and every year until canceled."
            : "No trial. Your Apple Account will be charged $4.99 at confirmation and every month until canceled.")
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
