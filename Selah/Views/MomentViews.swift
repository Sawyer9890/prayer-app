import SwiftUI

/// A card in Journey for one important prayer.
struct MomentRow: View {
    let moment: Moment
    let back: Route
    @Environment(AppModel.self) private var model

    var body: some View {
        Button { model.move(to: .moment(moment.id, back: back)) } label: {
            VStack(alignment: .leading, spacing: 7) {
                Text(moment.lastDay.formatted("EEE, MMMM d").uppercased())
                    .font(.system(size: 12, weight: .semibold))
                    .tracking(1)
                    .foregroundStyle(Color(0x905E3B))
                Text(moment.title).font(.baskerville(24)).tracking(-0.4)
                if !moment.about.isEmpty {
                    Text(moment.about).font(.system(size: 16)).foregroundStyle(Color(0x403A43)).lineLimit(2)
                }
                if !moment.outcome.isEmpty {
                    note(.leaf, moment.outcome).lineLimit(2)
                } else if moment.asksForOutcome(on: Day()) {
                    note(.heart, moment.question)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(0xFFFAF2, 0.8), in: .rect(cornerRadius: 19))
        }
        .accessibilityHint("Opens the prayer")
        .padding(.top, 15)
    }

    private func note(_ icon: Icon, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            icon.view(width: 15, line: icon == .leaf ? 3 : 1.6).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
            Text(text).font(.georgia(16, italic: true))
        }
        .foregroundStyle(Color(0x855426))
        .padding(.top, 5)
    }
}

/// The whole card: what it was for, the words that were prayed, and what happened afterwards.
struct MomentView: View {
    let id: UUID
    let back: Route
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics

    private var here: Route { .moment(id, back: back) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                BackButton { model.move(to: back) }
                if let moment = model.journal.moment(id) {
                    card(moment)
                    Button("Delete this card") { model.confirmDelete(moment, then: back) }
                        .font(.system(size: 13))
                        .foregroundStyle(Color(0x776B69))
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, metrics.w(5))
            .padding(.top, 4)
            .padding(.bottom, 18)
        }
        .scrollIndicators(.hidden)
        .background { Backdrop.paper.ignoresSafeArea() }
    }

    private func card(_ moment: Moment) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(moment.firstDay.formatted("MMMM d, yyyy")).font(.system(size: 13)).foregroundStyle(Color(0x905E3B))
            Text(moment.title)
                .font(.baskerville(36)).tracking(-1).padding(.top, 8).accessibilityAddTraits(.isHeader)
            if moment.days.count > 1 {
                Text("Prayed \(moment.days.count) times, last on \(moment.lastDay.formatted("MMMM d"))")
                    .font(.system(size: 14)).foregroundStyle(Color(0x6A605C)).padding(.top, 8)
            }
            section("What it was for", moment.about, add: "Add a note", edit: "Edit note", .about)
            heading("Your prayer")
            passage(moment.lines.joined(separator: "\n"))
            section(moment.question, moment.outcome, day: moment.outcomeDay, add: "Write it down", edit: "Edit", .outcome)
            Button("Pray again") { model.move(to: .prayer(PrayerRequest(moment), back: here)) }
                .buttonStyle(PillStyle())
                .frame(maxWidth: .infinity)
                .padding(.top, 26)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .background(Color(0xFFFAF2, 0.73), in: .rect(cornerRadius: 24))
    }

    @ViewBuilder private func section(
        _ title: String, _ text: String, day: Day? = nil, add: String, edit: String, _ part: MomentPart
    ) -> some View {
        heading(title)
        if !text.isEmpty {
            passage(text)
            if let day {
                Text("Written \(day.formatted("MMMM d, yyyy"))")
                    .font(.system(size: 13)).foregroundStyle(Color(0x6A605C)).padding(.top, 8)
            }
        }
        Button(text.isEmpty ? add : edit) { model.move(to: .editMoment(id, part, back: here)) }
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Color(0x855426))
            .frame(minHeight: 44)
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.georgia(22)).tracking(-0.4).padding(.top, 24).accessibilityAddTraits(.isHeader)
    }

    private func passage(_ text: String) -> some View {
        Text(text).font(.georgia(18)).lineHeight(1.5, size: 18).padding(.top, 12)
    }
}

/// After the Amen of an important prayer: a place to write what it was for, which can be skipped.
struct KeepMomentView: View {
    let topic: PrayerRequest.Topic
    /// The card made at the Amen, or `nil` if the user decides here whether to keep the prayer.
    let id: UUID?
    let next: Route
    @Environment(AppModel.self) private var model

    private var moment: Moment? { model.journal.moment(id) }

    var body: some View {
        if let moment {
            let isContinued = moment.days.count > 1
            WritingPage(
                title: "What was this prayer for?",
                detail: isContinued
                    ? "You’ve prayed this \(moment.days.count) times since \(moment.firstDay.formatted("MMMM d"))."
                    : "“\(moment.title)” is kept in Journey. Add a few words to remember it by.",
                placeholder: "I’m praying for…", initial: moment.about, limit: Moment.aboutLimit,
                action: "Save", skip: "Skip",
                onSkip: { model.move(to: next) },
                other: isContinued ? (title: "This is about something new", action: startNew) : nil
            ) { text in
                finish(model.journal.setAbout(text, of: moment.id))
            }
        } else {
            WritingPage(
                title: "Keep this prayer?",
                detail: "“\(topic.prayer.title)” will have its own card in Journey. A note is optional.",
                placeholder: "I’m praying for…", initial: "", limit: Moment.aboutLimit,
                action: "Keep in Journey", skip: "Not now", allowsBlank: true,
                onSkip: { model.move(to: next) }
            ) { text in
                finish(model.journal.keep(topic.prayer, in: topic.category.id, about: text))
            }
        }
    }

    private func finish(_ saved: Bool) -> Bool {
        if saved { model.move(to: next) }
        return saved
    }

    private func startNew() {
        guard let id else { return }
        model.show(.keepMoment(topic, id: model.journal.separateLastPrayer(of: id), next: next))
    }
}

enum MomentPart: Equatable { case about, outcome }

struct EditMomentView: View {
    let id: UUID
    let part: MomentPart
    let back: Route
    @Environment(AppModel.self) private var model

    var body: some View {
        if let moment = model.journal.moment(id) {
            let initial = part == .about ? moment.about : moment.outcome
            WritingPage(
                title: part == .about ? "What was this prayer for?" : moment.question,
                detail: moment.about.isEmpty || part == .about ? moment.title : "\(moment.title) · \(moment.about)",
                placeholder: part == .about ? "I’m praying for…" : "Since then…",
                initial: initial, limit: part == .about ? Moment.aboutLimit : Moment.outcomeLimit,
                action: "Save", skip: "Cancel", allowsBlank: !initial.isEmpty,
                onSkip: { model.move(to: back) }
            ) { text in
                let saved = part == .about
                    ? model.journal.setAbout(text, of: id) : model.journal.setOutcome(text, of: id)
                if saved { model.move(to: back) }
                return saved
            }
        }
    }
}

private struct WritingPage: View {
    let title: String
    let detail: String
    let placeholder: String
    let initial: String
    let limit: Int
    let action: String
    let skip: String
    var allowsBlank = false
    let onSkip: () -> Void
    var other: (title: String, action: () -> Void)?
    /// Returns whether the text was saved.
    let onSave: (String) -> Bool
    @Environment(\.metrics) private var metrics
    @FocusState private var isFocused: Bool
    @State private var text = ""
    @State private var failed = false
    /// The page is fading out, so a second tap must not save again.
    @State private var isDone = false

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text(title)
                    .font(.georgia(min(34, metrics.w(8.2))))
                    .tracking(-1)
                    .accessibilityAddTraits(.isHeader)
                Text(detail)
                    .font(.system(size: 15))
                    .lineHeight(1.5, size: 15, natural: 1.2)
                    .foregroundStyle(Color(0x6A605C))
                editor
                Text(failed ? "Storage unavailable. Please try again." : "Saved on this device only")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(0x716452))
                Button(action) {
                    isFocused = false
                    isDone = onSave(trimmed)
                    failed = !isDone
                }
                .buttonStyle(PillStyle())
                .disabled(trimmed.isEmpty && !allowsBlank)
                if let other { link(other.title, other.action) }
                link(skip, onSkip)
            }
            .multilineTextAlignment(.center)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity, minHeight: isFocused ? nil : metrics.h(88))
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .allowsHitTesting(!isDone)
        .padding(.horizontal, metrics.w(5.4))
        .background { Backdrop.reflection.ignoresSafeArea() }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button { isFocused = false } label: {
                    Image(systemName: "keyboard.chevron.compact.down")
                }
                .accessibilityLabel("Hide keyboard")
            }
        }
        .onAppear { text = initial }
        .onChange(of: text) { _, value in
            if value.count > limit { text = String(value.prefix(limit)) }
        }
    }

    private func link(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(title) {
            isFocused = false
            action()
        }
        .font(.system(size: 15))
        .foregroundStyle(Color(0x71685C))
        .frame(minHeight: 44)
    }

    private var editor: some View {
        TextEditor(text: $text)
            .font(.georgia(19))
            .lineHeight(1.5, size: 19)
            .multilineTextAlignment(.leading)
            .scrollContentBackground(.hidden)
            .focused($isFocused)
            .accessibilityLabel(title)
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(.georgia(19))
                        .foregroundStyle(Color(0x757575))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 8)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .frame(height: max(132, metrics.h(limit > Moment.aboutLimit ? 26 : 17)))
            .background(.white.opacity(0.6), in: .rect(cornerRadius: 20))
            .overlay { RoundedRectangle(cornerRadius: 20).stroke(Color(0xD9CCC0)) }
    }
}
