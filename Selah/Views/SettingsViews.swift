import SwiftUI

private struct SettingsPage<Content: View>: View {
    let title: String
    let back: Route
    let backName: String
    @ViewBuilder let content: Content
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Button { model.show(back) } label: {
                        Icon.chevron.view(width: 22, line: 1.6).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(tr("Back to %@", backName))
                    Text(title).font(.georgia(28)).tightened(0.6).accessibilityAddTraits(.isHeader)
                }
                .padding(.leading, -12)
                .padding(.top, metrics.h(1.8))
                .padding(.bottom, metrics.h(4))
                content
            }
            .padding(.horizontal, metrics.w(5.4))
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }
}

private struct SettingsGroup<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.horizontal, 18)
            .background(Color(0xFFFAF3, 0.58), in: .rect(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.6)) }
            .padding(.bottom, 22)
            .reveal(duration: 0.25)
    }
}

private struct SettingsDivider: View {
    var body: some View { Color(0x63482F, 0.1).frame(height: 1) }
}

private struct SettingsRow<Trailing: View>: View {
    let title: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
            Spacer()
            trailing.foregroundStyle(Color(0x826C56))
        }
        .font(.system(size: 16))
        .foregroundStyle(Color(0x433932))
        .frame(minHeight: 60)
        .contentShape(Rectangle())
    }
}

private struct RowArrow: View {
    var body: some View { Icon.chevron.view(width: 17, line: 1.6).rotationEffect(.degrees(180)).opacity(0.5) }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        SettingsPage(title: tr("Settings"), back: .journey(), backName: tr("Journey")) {
            SettingsGroup {
                Button { model.show(.personal) } label: { SettingsRow(title: tr("Personal info")) { RowArrow() } }
                SettingsDivider()
                Button { model.show(.language) } label: {
                    SettingsRow(title: tr("Language")) {
                        Text(model.language.name).font(.system(size: 13))
                        RowArrow()
                    }
                }
                SettingsDivider()
                Button {
                    if model.plus.isActive {
                        model.plus.end()
                    } else {
                        model.show(.plus(topic: "Selah Plus", close: .settings, resume: .settings))
                    }
                } label: {
                    SettingsRow(title: tr(model.plus.isActive ? "End Plus" : "Explore Selah Plus")) { RowArrow() }
                }
                SettingsDivider()
                Link(destination: URL(string: "https://discord.gg/cyf5ZQQpmV")!) {
                    SettingsRow(title: tr("Discord Group")) { Text("↗").accessibilityHidden(true) }
                }
            }
            SettingsGroup {
                Disclosure(title: tr("About Selah")) { paragraph(AppContent.copy.settings.about) }
                SettingsDivider()
                Disclosure(title: tr("Privacy & data")) {
                    paragraph(AppContent.copy.settings.privacy)
                    Button(tr("Clear profile & answers")) { model.confirmClearProfile() }
                        .foregroundStyle(Color(0x973F30))
                        .padding(.bottom, 20)
                }
            }
        }
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .lineHeight(1.55, size: 15, natural: 1.2)
            .foregroundStyle(Color(0x705F50))
            .padding(.bottom, 18)
    }
}

private struct Disclosure<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @State private var isOpen = false

    var body: some View {
        Button { isOpen.toggle() } label: {
            SettingsRow(title: title) {
                Text(isOpen ? "−" : "+").font(.system(size: 20)).accessibilityHidden(true)
            }
        }
        if isOpen { content }
    }
}

struct LanguageView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        SettingsPage(title: tr("Language"), back: .settings, backName: tr("Settings")) {
            SettingsGroup {
                row(nil, tr("Same as iPhone"))
                ForEach(AppLanguage.allCases, id: \.self) { language in
                    SettingsDivider()
                    row(language, language.name)
                }
            }
            Text(tr("Saved prayers and notes stay in the language they were written in."))
                .lineHeight(1.55, size: 15, natural: 1.2)
                .foregroundStyle(Color(0x705F50))
        }
    }

    private func row(_ choice: AppLanguage?, _ title: String) -> some View {
        let isOn = AppLanguage.chosen == choice
        return Button { model.choose(choice) } label: {
            SettingsRow(title: title) { if isOn { Text("✓").font(.system(size: 20)).accessibilityHidden(true) } }
        }
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("language.\(choice?.rawValue ?? "phone")")
    }
}

struct PersonalInfoView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        SettingsPage(title: tr("Personal info"), back: .settings, backName: tr("Settings")) {
            SettingsGroup {
                ForEach(Array(AppContent.questionnaire.profile.enumerated()), id: \.element.id) { index, field in
                    if index > 0 { SettingsDivider() }
                    Button { model.show(.editDetail(index)) } label: {
                        SettingsRow(title: tr(field.title)) {
                            let value = model.profile.detail(field.id)
                            Text(tr(value.isEmpty ? "Not set" : value))
                                .font(.system(size: 13))
                                .multilineTextAlignment(.trailing)
                            RowArrow()
                        }
                    }
                }
            }
            Text(tr("Changes are saved on this device.")).foregroundStyle(Color(0x705F50))
        }
    }
}

struct EditDetailView: View {
    let field: Questionnaire.ProfileField
    @Environment(AppModel.self) private var model
    @State private var text = ""

    var body: some View {
        SettingsPage(title: tr(field.title), back: .personal, backName: tr("Personal info")) {
            SettingsGroup {
                if let options = field.options {
                    ForEach(Array(options.enumerated()), id: \.element) { index, option in
                        if index > 0 { SettingsDivider() }
                        let isOn = model.profile.detail(field.id) == option
                        Button { save(option) } label: {
                            SettingsRow(title: tr(option)) { if isOn { Text("✓").font(.system(size: 20)) } }
                        }
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                } else {
                    TextField(tr("Country name"), text: $text)
                        .font(.system(size: 16))
                        .textContentType(.countryName)
                        .submitLabel(.done)
                        .onSubmit { saveCountry() }
                        .onChange(of: text) { _, value in
                            if value.count > 60 { text = String(value.prefix(60)) }
                        }
                        .frame(minHeight: 60)
                        .accessibilityLabel(tr("Country"))
                    SettingsDivider()
                    Button { saveCountry() } label: { SettingsRow(title: tr("Save")) {} }
                }
            }
        }
        .onAppear { text = tr(model.profile.detail(field.id)) }
    }

    /// An unchanged "Prefer not to say" is saved in English, like every other answer.
    private func saveCountry() {
        let declined = "Prefer not to say"
        save(text == tr(declined) ? declined : text)
    }

    private func save(_ value: String) {
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        model.profile.setDetail(value, for: field.id)
        model.show(.personal)
    }
}
