import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var metrics = Metrics()
    @State private var isKeyboardShown = false

    var body: some View {
        VStack(spacing: 0) {
            screen
                .id(model.routeID)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(model.opacity)
                .offset(y: model.offset)
                .allowsHitTesting(!model.isBlessing)
                .accessibilityHidden(model.isBlessing)
            if let tab = model.route.tab, !isKeyboardShown {
                TabBar(selected: tab).zIndex(1)
            }
        }
        // Redraws everything, including what stays on screen between routes.
        .id(model.language)
        .foregroundStyle(Color.ink)
        .font(.system(size: 15))
        .buttonStyle(PressStyle())
        .environment(\.metrics, metrics)
        .environment(\.colorScheme, .light)
        .background { Backdrop.page.ignoresSafeArea() }
        .background {
            GeometryReader { proxy in
                Color.clear.onChange(of: proxy.size, initial: true) { _, size in
                    metrics = Metrics(width: size.width, height: size.height)
                }
            }
            .ignoresSafeArea(.keyboard)
        }
        .overlay {
            if model.isBlessing {
                BlessingView().environment(\.metrics, metrics).opacity(model.blessingOpacity)
            }
        }
        .overlay {
            if let confirmation = model.confirmation {
                ConfirmationView(confirmation: confirmation).environment(\.metrics, metrics)
            }
        }
        .preferredColorScheme(model.route.hasDarkTop && !model.isBlessing ? .dark : .light)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            NSLog("DIAG keyboard will show")
            isKeyboardShown = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            NSLog("DIAG keyboard will hide")
            isKeyboardShown = false
        }
    }

    @ViewBuilder private var screen: some View {
        switch model.route {
        case .onboarding(step: 0): WelcomeView()
        case .onboarding(let step): QuestionView(step: step)
        case .companion: CompanionView()
        case .today(let stop): TodayView(stop: stop)
        case .explore: ExploreView()
        case .category(let index): CategoryView(index: index)
        case .prayer(let request, let back): PrayerView(request: request, back: back)
        case .reflect(let turnIntoPrayer): ReflectView(turnIntoPrayer: turnIntoPrayer)
        case .savedReflection(let id, let back): SavedReflectionView(id: id, back: back)
        case .keepMoment(let topic, let id, let next): KeepMomentView(topic: topic, id: id, next: next)
        case .moment(let id, let back): MomentView(id: id, back: back)
        case .editMoment(let id, let part, let back): EditMomentView(id: id, part: part, back: back)
        case .reflectionLocked: ReflectionLockedView()
        case .journey(let day, let bloom): JourneyView(day: day, bloom: bloom)
        case .settings: SettingsView()
        case .language: LanguageView()
        case .personal: PersonalInfoView()
        case .editDetail(let index): EditDetailView(field: AppContent.questionnaire.profile[index])
        case .plus(let topic, let close, let resume): PlusView(topic: topic, close: close, resume: resume)
        }
    }
}

private struct TabBar: View {
    let selected: Route.Tab
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack {
            tab(.today, tr("Today"), .today, .today(stop: TimeOfDay.current))
            tab(.explore, tr("Explore"), .explore, .explore)
            tab(.journey, tr("Journey"), .journey, .journey())
        }
        .frame(height: 76)
        .background { Color(0xFCFAF5).ignoresSafeArea(edges: .bottom) }
        .overlay(alignment: .top) { Color(0x665535, 0.08).frame(height: 1) }
    }

    private func tab(_ tab: Route.Tab, _ title: String, _ icon: Icon, _ route: Route) -> some View {
        Button { NSLog("DIAG tab %@", title); model.show(route) } label: {
            VStack(spacing: 5) {
                icon.view(width: 25)
                Text(title).font(.system(size: 12, weight: tab == selected ? .semibold : .regular))
            }
            .foregroundStyle(tab == selected ? Color(0x855426) : Color(0x797984))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityAddTraits(tab == selected ? .isSelected : [])
    }
}

private struct BlessingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFolded = false

    var body: some View {
        VStack(spacing: 30) {
            ZStack {
                hand
                hand.scaleEffect(x: -1)
            }
            Text(AppContent.copy.blessing)
                .font(.baskerville(32, italic: true))
                .reveal(delay: 0.36)
        }
        .foregroundStyle(Color(0x704628))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            EllipticalGradient(
                [(Color(0xFFF9DC), 0), (Color(0xFFDFA8), 0.23), (Color(0xD9AF9E), 0.52), (Color(0x767798), 1)],
                center: UnitPoint(x: 0.5, y: 0.44), radius: 0.75
            )
            .ignoresSafeArea()
        }
        .accessibilityElement(children: .combine)
        .reveal(from: 0, scale: 1.06)
        .onAppear {
            withAnimation(reduceMotion ? nil : .timingCurve(0.23, 1, 0.32, 1, duration: 0.72)) { isFolded = true }
        }
    }

    private var hand: some View {
        Icon.hand.view(width: 107, line: 1.65)
            .rotationEffect(.degrees(isFolded ? 0 : -22), anchor: UnitPoint(x: 0.5, y: 0.8))
            .offset(x: isFolded ? 0 : -10)
            .opacity(isFolded ? 1 : 0)
    }
}

private struct ConfirmationView: View {
    let confirmation: Confirmation
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics

    var body: some View {
        ZStack {
            Color(0x221B25, 0.35).background(.ultraThinMaterial.opacity(0.6)).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                Text(confirmation.title).font(.georgia(25)).tightened(0.6)
                if !confirmation.message.isEmpty {
                    Text(confirmation.message)
                        .lineHeight(1.55, size: 15, natural: 1.2)
                        .foregroundStyle(Color(0x705F50))
                        .padding(.top, 14)
                }
                HStack(spacing: 10) {
                    Button { model.confirmation = nil } label: { label(tr("Cancel")) }
                        .foregroundStyle(Color(0x48372B))
                        .background(Color(0xF1E8DC), in: .capsule)
                    Button {
                        model.confirmation = nil
                        confirmation.confirm()
                    } label: { label(confirmation.action) }
                        .foregroundStyle(.white)
                        .background(Color(0xA24136), in: .capsule)
                }
                .padding(.top, 22)
            }
            .foregroundStyle(Color(0x3D3129))
            .padding(26)
            .frame(width: min(metrics.w(86), 350))
            .background(Color(0xFFFAF2), in: .rect(cornerRadius: 26))
            .shadow(color: Color(0x2F211F, 0.19), radius: 31, y: 18)
            .reveal(duration: 0.25)
        }
        .font(.system(size: 15))
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(.isModal)
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 16, weight: .medium)).frame(maxWidth: .infinity).frame(height: 46)
    }
}

extension UIWindow {
    static func diagnose() {
        let a = class_getInstanceMethod(UIWindow.self, #selector(UIWindow.sendEvent(_:)))!
        let b = class_getInstanceMethod(UIWindow.self, #selector(UIWindow.diagSendEvent(_:)))!
        method_exchangeImplementations(a, b)
    }

    @objc func diagSendEvent(_ event: UIEvent) {
        for touch in event.allTouches ?? [] where touch.phase != .moved && touch.phase != .stationary {
            let point = touch.location(in: nil)
            NSLog("DIAG touch phase %d at %.0f,%.0f window %@ view %@ age %.3f", touch.phase.rawValue, point.x, point.y,
                  String(describing: type(of: self)), touch.view.map { String(describing: type(of: $0)) } ?? "nil",
                  ProcessInfo.processInfo.systemUptime - touch.timestamp)
        }
        diagSendEvent(event)
    }
}
