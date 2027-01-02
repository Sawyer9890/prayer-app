import SwiftUI

struct ReflectView: View {
    let turnIntoPrayer: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var isFocused: Bool
    @State private var text = ""
    @State private var hint = ""
    @State private var entryID: UUID?
    @State private var day = Day()
    @State private var isGenerating = false
    @State private var dictation = Dictation()

    private static let limit = 600

    private var isBlank: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text(tr("What happened today?"))
                    .font(.georgia(min(39, metrics.w(9.2))))
                    .tightened(1.4)
                    .accessibilityAddTraits(.isHeader)
                editor
                Text(dictation.message ?? hint)
                    .font(.system(size: 13))
                    .foregroundStyle(Color(0x716452))
                    .multilineTextAlignment(.center)
                Button(tr("Turn today into a prayer"), action: turn)
                    .buttonStyle(PillStyle())
                    .disabled(isBlank || isGenerating)
            }
            .padding(.top, 24)
            .padding(.bottom, isFocused ? 72 : 24)
            .frame(maxWidth: .infinity, minHeight: isFocused ? nil : metrics.h(76))
            .padding(.top, 52)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .overlay(alignment: .topLeading) { BackButton { model.move(to: .reflectionStop) } }
        .padding(.horizontal, metrics.w(5.4))
        .background { Backdrop.reflection.ignoresSafeArea() }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button { isFocused = false } label: {
                    Image(systemName: "keyboard.chevron.compact.down")
                }
                .accessibilityLabel(tr("Hide keyboard"))
            }
        }
        .onAppear(perform: open)
        .onDisappear { dictation.cancel() }
        .onChange(of: text) { _, value in
            if value.count > Self.limit { text = String(value.prefix(Self.limit)) } else { save() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { _ = reopenIfDayChanged() } else { dictation.stop() }
        }
    }

    private var editor: some View {
        TextEditor(text: $text)
            .font(.georgia(19))
            .lineHeight(1.5, size: 19)
            .scrollContentBackground(.hidden)
            .focused($isFocused)
            .disabled(dictation.isRecording)
            .accessibilityLabel(tr("Today’s reflection"))
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(tr("Today, I…"))
                        .font(.georgia(19))
                        .foregroundStyle(Color(0x757575))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 8)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 13)
            .padding(.top, 10)
            .padding(.bottom, 58)
            // Shorter while typing, so that the button stays clear of the bar above the keyboard.
            .frame(height: max(164, metrics.h(isFocused ? 21 : 26)))
            .background(.white.opacity(0.6), in: .rect(cornerRadius: 20))
            .overlay { RoundedRectangle(cornerRadius: 20).stroke(Color(0xD9CCC0)) }
            .overlay(alignment: .bottomTrailing) { mic.padding(10) }
    }

    private var mic: some View {
        Button(action: toggleDictation) {
            Icon.mic.view(width: 22, line: 1.6)
                .foregroundStyle(dictation.isRecording ? .white : Color.ink)
                .frame(width: 45, height: 45)
                .background(dictation.isRecording ? Color(0xAE5051) : Color(0xEEE4D7), in: .circle)
        }
        .accessibilityLabel(tr(dictation.isRecording ? "Stop dictation" : "Start dictation"))
    }

    private func open() {
        if let entry = model.journal.reflection(on: day) {
            entryID = entry.id
            text = entry.note
        }
        save()
        if turnIntoPrayer { turn() }
    }

    private func save() {
        guard !reopenIfDayChanged() else { return }
        let result = model.journal.write(text, to: entryID, on: day)
        entryID = result.id
        if !result.saved {
            hint = tr("Storage unavailable · this session only")
        } else if entryID != nil {
            hint = tr("Saved · One prayer per day. Generating locks this entry.")
        } else {
            hint = tr("Auto-saves in Journey on this device")
        }
    }

    /// Past midnight, this page belongs to a new day and yesterday's text stays in Journey.
    private func reopenIfDayChanged() -> Bool {
        guard day != Day() else { return false }
        model.show(model.todaysReflection)
        return true
    }

    private func toggleDictation() {
        if dictation.isRecording { return dictation.stop() }
        isFocused = false
        let base = text.isEmpty ? "" : text + AppLanguage.current.sentenceSpace
        Task {
            await dictation.start { heard in text = String((base + heard).prefix(Self.limit)) }
        }
    }

    private func turn() {
        guard !isGenerating, !reopenIfDayChanged() else { return }
        dictation.cancel()
        isFocused = false
        guard model.plus.isActive else {
            return model.move(to: .plus(
                topic: tr("A prayer for your day"), close: .reflect(), resume: .reflect(turnIntoPrayer: true)))
        }
        guard let entryID, let entry = model.journal.entry(entryID) else { return }
        isGenerating = true
        let language = AppLanguage.current
        let screen = model.routeID
        Task {
            defer { isGenerating = false }
            guard let prayer = try? await model.generator.prayer(for: entry.note, in: language) else {
                hint = tr("Your prayer couldn’t be created. Please try again.")
                return
            }
            guard model.journal.attach(prayer: prayer, in: language, to: entryID), let saved = model.journal.entry(entryID) else {
                hint = tr("Storage unavailable. Please try again.")
                return
            }
            // The prayer is saved either way, but don't pull the user back if they moved on.
            guard screen == model.routeID else { return }
            let back = Route.savedReflection(entryID, back: .reflectionStop)
            model.move(to: .prayer(PrayerRequest(reflection: saved), back: back))
        }
    }
}

struct SavedReflectionView: View {
    let id: UUID
    let back: Route
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                BackButton { model.move(to: back) }
                if let entry = model.journal.entry(id), let prayer = entry.prayer {
                    let language = entry.language ?? .english
                    VStack(alignment: .leading, spacing: 0) {
                        Text(entry.day.formatted("yyyy-M-d")).font(.system(size: 12)).tracking(2)
                        heading(tr("Your day"))
                        passage(entry.note)
                        heading(tr("Your prayer"))
                        passage("\(PrayerText.opening(in: language))\n\(prayer)\n\(PrayerText.closing(in: language))")
                        Button(tr(model.plus.isActive ? "Listen or pray again" : "Pray again")) {
                            let here = Route.savedReflection(id, back: back)
                            model.move(to: .prayer(PrayerRequest(reflection: entry), back: here))
                        }
                        .buttonStyle(PillStyle())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(24)
                    .background(Color(0xFFFAF2, 0.73), in: .rect(cornerRadius: 24))
                }
            }
            .padding(.horizontal, metrics.w(5))
            .padding(.top, 4)
            .padding(.bottom, 18)
        }
        .scrollIndicators(.hidden)
        .background { Backdrop.paper.ignoresSafeArea() }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.georgia(26)).tightened(0.6).padding(.top, 24).accessibilityAddTraits(.isHeader)
    }

    private func passage(_ text: String) -> some View {
        Text(text).font(.georgia(20)).lineHeight(1.55, size: 20).padding(.vertical, 20)
    }
}

struct ReflectionLockedView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics

    var body: some View {
        VStack(spacing: 22) {
            Text(tr("Today’s reflection was deleted.")).font(.georgia(26)).tightened(0.6)
            Text(tr("Your next reflection opens tomorrow."))
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topLeading) { BackButton { model.move(to: .reflectionStop) } }
        .padding(.horizontal, metrics.w(5))
        .background { Backdrop.paper.ignoresSafeArea() }
    }
}
