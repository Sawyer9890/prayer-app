import SwiftUI

@main
struct SelahApp: App {
    @State private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UIWindow.diagnose()
        #if DEBUG
        // UI tests start from a clean install.
        if ProcessInfo.processInfo.arguments.contains("-resetData") {
            FileStore<[JournalEntry]>(name: "journal").delete()
            FileStore<[Moment]>(name: "moments").delete()
            FileStore<Profile.Stored>(name: "profile").delete()
            FileStore<DailyContent>(name: "daily").delete()
            AppLanguage.choose(nil)
        }
        // UI tests see what Journey looks like a few days after an important prayer.
        if ProcessInfo.processInfo.arguments.contains("-ageMoments") {
            let store = FileStore<[Moment]>(name: "moments")
            let aged = (store.load() ?? []).map { moment in
                var moment = moment
                moment.days = moment.days.map { Day($0.date.addingTimeInterval(-4 * 86_400)) }
                return moment
            }
            store.save(aged)
        }
        #endif
        _model = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView().environment(model)
        }
        .onChange(of: scenePhase, initial: true) {
            guard scenePhase == .active else { return }
            Task { await model.daily.refresh() }
        }
    }
}
