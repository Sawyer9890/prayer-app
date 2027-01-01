import SwiftUI

@main
struct SelahApp: App {
    @State private var model: AppModel

    init() {
        #if DEBUG
        // UI tests start from a clean install.
        if ProcessInfo.processInfo.arguments.contains("-resetData") {
            FileStore<[JournalEntry]>(name: "journal").delete()
            FileStore<Profile.Stored>(name: "profile").delete()
        }
        #endif
        _model = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView().environment(model)
        }
    }
}
