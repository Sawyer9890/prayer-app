import Observation
import SwiftUI

struct PrayerRequest: Equatable {
    let title: String
    let lines: [String]
    /// Set when the prayer was made from a reflection.
    var reflection: UUID?
    /// Set when the prayer was chosen in Explore.
    var topic: Topic?
    /// Set when a prayer kept in Journey is prayed again.
    var moment: UUID?

    struct Topic: Equatable {
        let prayer: Prayer
        let category: PrayerCategory
    }

    init(_ prayer: Prayer, in category: PrayerCategory? = nil) {
        title = prayer.title
        lines = prayer.lines
        topic = category.map { Topic(prayer: prayer, category: $0) }
    }

    init(_ moment: Moment) {
        title = moment.localizedTitle
        lines = moment.lines
        self.moment = moment.id
    }

    init(reflection entry: JournalEntry) {
        title = tr("Today’s reflection")
        lines = PrayerText.lines(for: entry.prayer ?? "", in: entry.language ?? .english)
        reflection = entry.id
    }
}

/// The screen on display. Screens that can be reached from several places carry where to return to.
indirect enum Route: Equatable {
    case onboarding(step: Int)
    case companion
    case today(stop: Int)
    case explore
    case category(Int)
    case prayer(PrayerRequest, back: Route)
    /// `turnIntoPrayer` continues straight to the prayer, after subscribing.
    case reflect(turnIntoPrayer: Bool = false)
    case savedReflection(UUID, back: Route)
    /// Today's reflection was prayed and then deleted, so the next one opens tomorrow.
    case reflectionLocked
    /// Follows the Amen of a prayer that can be kept. `id` is `nil` until the user chooses to keep it.
    case keepMoment(PrayerRequest.Topic, id: UUID?, next: Route)
    case moment(UUID, back: Route)
    case editMoment(UUID, MomentPart, back: Route)
    case journey(day: Day? = nil, bloom: Bool = false)
    case settings
    case language
    case personal
    case editDetail(Int)
    case plus(topic: String, close: Route, resume: Route)

    /// The last stop on Today, after the five prayers.
    static var reflectionStop: Route { .today(stop: AppContent.library.today.count) }

    enum Tab: CaseIterable {
        case today, explore, journey
    }

    /// The selected tab, or `nil` on full-screen pages that hide the tab bar.
    var tab: Tab? {
        switch self {
        case .today, .reflect: .today
        case .explore, .category: .explore
        case .journey, .settings, .language, .personal, .editDetail: .journey
        case .onboarding, .companion, .prayer, .savedReflection, .reflectionLocked, .keepMoment, .moment, .editMoment,
            .plus: nil
        }
    }

    /// Dark artwork at the top of the screen needs a light status bar.
    var hasDarkTop: Bool {
        switch self {
        case .onboarding(step: 0), .companion, .category, .plus: true
        default: false
        }
    }
}

struct Confirmation: Identifiable {
    let id = UUID()
    let title: String
    var message = ""
    let action: String
    let confirm: @MainActor () -> Void
}

@MainActor @Observable
final class AppModel {
    let journal: Journal
    let profile: Profile
    let daily = DailyPrayers()
    let plus = PlusStore()
    let reader = PrayerReader()
    let generator: any PrayerGenerator = TemplatePrayerGenerator()

    private(set) var route: Route
    private(set) var routeID = 0
    private(set) var language = AppLanguage.current
    private(set) var opacity = 1.0
    private(set) var offset = 0.0
    private(set) var isBlessing = false
    private(set) var blessingOpacity = 1.0
    var confirmation: Confirmation?
    var month = Month()

    private var isMoving = false

    init() {
        let profile = Profile()
        journal = Journal()
        self.profile = profile
        route = profile.isComplete ? .today(stop: TimeOfDay.current) : .onboarding(step: 0)
    }

    var reducesMotion: Bool { UIAccessibility.isReduceMotionEnabled }

    /// Changes the language of the whole app at once. `nil` follows the phone.
    func choose(_ choice: AppLanguage?) {
        AppLanguage.choose(choice)
        language = .current
        show(.settings)
    }

    /// Shows a screen at once, like switching tabs.
    func show(_ next: Route) {
        reader.stop()
        route = next
        routeID += 1
    }

    /// Fades to a screen.
    func move(to next: Route) {
        guard !isMoving else { return }
        guard !reducesMotion else { return show(next) }
        isMoving = true
        withAnimation(.easeOut(duration: 0.15)) {
            opacity = 0.25
        } completion: {
            self.show(next)
            self.opacity = 0.35
            self.offset = 6
            self.isMoving = false
            withAnimation(.easeOut(duration: 0.3)) {
                self.opacity = 1
                self.offset = 0
            }
        }
    }

    func openPrayer(_ prayer: Prayer, in category: Int) {
        let back = Route.category(category)
        let chosen = AppContent.library.categories[category]
        let next = Route.prayer(PrayerRequest(prayer, in: chosen), back: back)
        move(to: chosen.free || plus.isActive ? next : .plus(topic: prayer.title, close: back, resume: next))
    }

    /// "What happened today?" opens today's saved prayer once there is one.
    var todaysReflection: Route {
        let today = Day()
        if let entry = journal.reflection(on: today), entry.prayer != nil {
            return .savedReflection(entry.id, back: .reflectionStop)
        }
        return journal.usedReflectionPrayer(on: today) ? .reflectionLocked : .reflect()
    }

    func finishOnboarding() { bless(then: .companion) }

    func amen(_ request: PrayerRequest, back: Route) {
        guard !isBlessing else { return }
        reader.stop()
        let first = journal.amen(title: request.title, reflection: request.reflection)
        month = Month()
        let next: Route = if first {
            .journey(bloom: true)
        } else if request.reflection != nil {
            .reflectionStop
        } else {
            back
        }
        if let id = request.moment { journal.prayAgain(id) }
        bless(then: keepMoment(request.topic, next: next) ?? next)
    }

    /// Everyday prayers are only counted. The others get a card in Journey, or the offer of one.
    private func keepMoment(_ topic: PrayerRequest.Topic?, next: Route) -> Route? {
        guard let topic, let keep = topic.category.keep else { return nil }
        let id = keep == .always ? journal.keepOrContinue(topic.prayer, in: topic.category.id) : nil
        return .keepMoment(topic, id: id, next: next)
    }

    private func bless(then next: Route) {
        guard !isBlessing else { return }
        blessingOpacity = 1
        isBlessing = true
        Task {
            try? await Task.sleep(for: .seconds(reducesMotion ? 0.9 : 1.7))
            show(next)
            // Let the next screen settle first. Animating the removal in the same update as
            // Today's initial scroll left the blessing on screen for good.
            try? await Task.sleep(for: .milliseconds(50))
            if !reducesMotion {
                withAnimation(.easeOut(duration: 0.36)) { blessingOpacity = 0 }
                try? await Task.sleep(for: .milliseconds(360))
            }
            isBlessing = false
        }
    }

    func confirmDelete(_ entry: JournalEntry, then next: Route) {
        let date = entry.day.formatted("MMMM d, yyyy")
        var message = entry.prayer == nil
            ? tr("Your reflection from %@ will be permanently removed from this device.", date)
            : tr("Your reflection and its prayer from %@ will be permanently removed from this device.", date)
        message += tr(" Your prayer count won’t change.")
        if entry.day == Day() && entry.generated {
            message += tr(" You can write another reflection and create a new prayer tomorrow.")
        }
        confirmation = Confirmation(
            title: tr(entry.prayer == nil ? "Delete reflection?" : "Delete reflection and prayer?"),
            message: message, action: tr("Delete")
        ) {
            self.journal.deleteReflection(entry.id)
            self.show(next)
        }
    }

    func confirmDelete(_ moment: Moment, then next: Route) {
        confirmation = Confirmation(
            title: tr("Delete this card?"),
            message: tr(
                "Your “%1$@” card from %2$@ and everything you wrote on it will be permanently removed from this device.",
                moment.localizedTitle, moment.firstDay.formatted("MMMM d, yyyy"))
                + tr(" Your prayer count won’t change."),
            action: tr("Delete")
        ) {
            self.journal.deleteMoment(moment.id)
            self.show(next)
        }
    }

    func confirmClearHistory() {
        confirmation = Confirmation(title: tr("Clear all history?"), action: tr("Clear")) {
            self.journal.clear()
            self.show(.journey())
        }
    }

    func confirmClearProfile() {
        confirmation = Confirmation(
            title: tr("Clear personal info?"),
            message: tr("Your profile and questionnaire answers will be removed.")
                + tr(" Your prayers and reflections will stay in Journey.")
                + tr(" You’ll be asked to set up your profile again."),
            action: tr("Clear")
        ) {
            self.profile.clear()
            self.show(.onboarding(step: 0))
        }
    }
}
