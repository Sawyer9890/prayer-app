import SwiftUI

struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics
    private let copy = AppContent.copy.welcome

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            Text(copy.title)
                .font(.baskerville(metrics.h(5.25, 30...47)))
                .tightened(0.7)
            Text(copy.body)
                .font(.georgia(metrics.h(2.1, 15...19)))
                .lineHeight(1.5, size: metrics.h(2.1, 15...19))
                .frame(maxWidth: 250)
                .padding(.top, 12)
                .padding(.bottom, metrics.h(3))
            Button(copy.action) { model.move(to: .onboarding(step: 1)) }
                .buttonStyle(PillStyle(fill: Color(0xFFF8EE), text: Color(0x333149)))
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color(0xFFFAF2))
        .padding(.bottom, metrics.h(6))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Backdrop.sky(LinearGradient([
                (Color(0x051225, 0), 0.53), (Color(0x051225, 0.33), 0.64), (Color(0x051226), 0.91),
            ]))
            .ignoresSafeArea()
        }
    }
}

struct QuestionView: View {
    let step: Int
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics

    private var question: Questionnaire.Step? {
        let steps = AppContent.questionnaire.steps
        return step <= steps.count ? steps[step - 1] : nil
    }

    private var total: Int { AppContent.questionnaire.steps.count + 1 }

    private var canContinue: Bool {
        question.map { !model.profile.answers(for: $0).isEmpty } ?? model.profile.hasAllDetails
    }

    private var hint: String {
        let copy = AppContent.copy.questionnaire
        guard let question else { return copy.profileHint }
        return question.multiple ? copy.multipleHint + AppLanguage.current.sentenceSpace + copy.storageHint : copy.storageHint
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    Text("\(step) / \(total)").accessibilityLabel(tr("Step %1$@ of %2$@", step, total))
                    HStack {
                        Button { model.show(.onboarding(step: step - 1)) } label: {
                            Icon.chevron.view(width: 22, line: 1.6).frame(width: 42, height: 44)
                        }
                        .accessibilityLabel(tr("Previous"))
                        Spacer()
                    }
                }
                .frame(height: 78)
                GeometryReader { proxy in
                    Color(0xDED8CF)
                    Color(0x987350).frame(width: proxy.size.width * CGFloat(step) / CGFloat(total))
                }
                .frame(height: 4)
                .accessibilityHidden(true)
                Text(question.map { tr($0.title) } ?? AppContent.copy.questionnaire.profileTitle)
                    .font(.georgia(35))
                    .tightened(1.4)
                    .padding(.top, metrics.h(question == nil ? 3 : 6))
                    .accessibilityAddTraits(.isHeader)
                Text(hint)
                    .font(.system(size: 14))
                    .lineHeight(1.6, size: 14, natural: 1.2)
                    .foregroundStyle(Color(0x746F72))
                    .padding(.top, 14)
                answers.padding(.vertical, 24)
                Button(tr(step == total ? "Finish" : "Continue")) {
                    if step == total { model.finishOnboarding() } else { model.move(to: .onboarding(step: step + 1)) }
                }
                .buttonStyle(PillStyle(fillsWidth: true, disabledOpacity: 0.36))
                .disabled(!canContinue)
            }
            .padding(.horizontal, metrics.w(7))
            .padding(.bottom, 35)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { Backdrop.full.ignoresSafeArea() }
    }

    @ViewBuilder private var answers: some View {
        if let question {
            VStack(spacing: 8) {
                ForEach(question.options, id: \.self) { option in
                    let isOn = model.profile.answers(for: question).contains(option)
                    Button { model.profile.toggle(option, for: question) } label: {
                        HStack {
                            Text(tr(option))
                            Spacer()
                            if isOn { Text("✓").accessibilityHidden(true) }
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 15)
                        .background(isOn ? Color(0xEEE5D8) : .white.opacity(0.61), in: .rect(cornerRadius: 17))
                        .overlay {
                            RoundedRectangle(cornerRadius: 17)
                                .stroke(isOn ? Color(0x95704C) : Color(0x544838, 0.125))
                        }
                    }
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(AppContent.questionnaire.profile) { ProfileFieldView(field: $0) }
            }
        }
    }
}

private struct ProfileFieldView: View {
    let field: Questionnaire.ProfileField
    @Environment(AppModel.self) private var model
    @State private var typed = ""

    private static let declined = "Prefer not to say"

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr(field.title)).font(.baskerville(21)).accessibilityAddTraits(.isHeader)
            if field.options == nil {
                TextField(tr("Country name"), text: $typed)
                    .textContentType(.countryName)
                    .submitLabel(.done)
                    .padding(13)
                    .background(Color(0xFFFAF6, 0.75), in: .rect(cornerRadius: 14))
                    .overlay { RoundedRectangle(cornerRadius: 14).stroke(Color(0x393957, 0.13)) }
                    .accessibilityLabel(tr("Country"))
                    .onChange(of: typed) { _, value in
                        if value.count > 60 { typed = String(value.prefix(60)) }
                        // Choosing "Prefer not to say" empties the field, which must not undo the choice.
                        if !value.isEmpty || model.profile.detail(field.id) != Self.declined {
                            model.profile.setDetail(typed, for: field.id)
                        }
                    }
            }
            FlowLayout {
                ForEach(field.options ?? [Self.declined], id: \.self) { chip($0) }
            }
        }
        .onAppear {
            let saved = model.profile.detail(field.id)
            if field.options == nil, saved != Self.declined { typed = saved }
        }
    }

    private func chip(_ option: String) -> some View {
        let isOn = model.profile.detail(field.id) == option
        return Button {
            model.profile.setDetail(option, for: field.id)
            typed = ""
        } label: {
            Text(tr(option))
                .font(.system(size: 14))
                .foregroundStyle(isOn ? .white : Color.ink)
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
                .background(isOn ? Color(0x444960) : Color(0xFFFAF6, 0.75), in: .rect(cornerRadius: 16))
                .overlay {
                    RoundedRectangle(cornerRadius: 16).stroke(isOn ? Color(0x444960) : Color(0x393957, 0.13))
                }
        }
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("\(field.id).\(option)")
    }
}

struct CompanionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics
    private let copy = AppContent.copy.companion

    var body: some View {
        let body = metrics.h(2.15, 15...19)
        ScrollView {
            VStack(spacing: 0) {
                Text(copy.title)
                    .font(.baskerville(metrics.h(4.4, 26...39)))
                    .tightened(1.4)
                    .padding(.bottom, metrics.h(4))
                    .reveal(duration: 0.78)
                ForEach(Array(copy.sections.enumerated()), id: \.offset) { index, section in
                    VStack(spacing: metrics.h(0.8)) {
                        Text(section.title)
                            .font(.georgia(metrics.h(3.5, 22...31), italic: true))
                            .foregroundStyle(Color(0xFFE1AF))
                        Text(section.body)
                            .font(.georgia(body))
                            .lineHeight(1.38, size: body)
                            .foregroundStyle(.white)
                            .frame(maxWidth: 315)
                    }
                    .padding(.bottom, metrics.h(3.5))
                    .reveal(delay: [0.48, 1.14, 1.8][min(index, 2)], duration: 0.78)
                }
                Button(copy.action) { model.move(to: .today(stop: TimeOfDay.current)) }
                    .buttonStyle(PillStyle(fill: Color(0xFFF5DE), text: Color(0x253347)))
                    .reveal(delay: 2.3, duration: 0.78)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, metrics.w(7))
            .frame(maxWidth: .infinity, minHeight: metrics.height)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Color(0xFFFAF2))
        .background {
            Backdrop.sky(LinearGradient([
                (Color(0x132C58, 0.66), 0), (Color(0x142446, 0.85), 0.38), (Color(0x07172F, 0.96), 1),
            ]))
            .ignoresSafeArea()
        }
    }
}
