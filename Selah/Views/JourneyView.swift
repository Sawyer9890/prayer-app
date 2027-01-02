import SwiftUI

struct JourneyView: View {
    let day: Day?
    let bloom: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics

    private var month: Month { model.month }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Spacer()
                    Button { model.show(.settings) } label: {
                        Icon.gear.view(width: 23, line: 1.6).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(tr("Settings"))
                }
                .padding(.top, 4)
                VStack(spacing: 0) {
                    header
                    calendar
                    summary
                }
                .padding(.horizontal, metrics.w(4))
                .background(Color(0xFFFDF7, 0.7), in: .rect(cornerRadius: 28))
                .shadow(color: Color(0x514035, 0.04), radius: 10, y: 6)
                .padding(.top, 6)
                .padding(.bottom, 22)
                if day != nil {
                    textButton(tr("Show all this month")) { model.show(.journey()) }
                }
                moments
                Text(tr("Daily reflections"))
                    .font(.baskerville(27)).tightened(0.6).accessibilityAddTraits(.isHeader)
                reflections
                if !model.journal.entries.isEmpty {
                    textButton(tr("Clear history")) { model.confirmClearHistory() }
                }
            }
            .padding(.horizontal, metrics.w(5))
            .padding(.bottom, 18)
        }
        .scrollIndicators(.hidden)
        .background { Backdrop.paper.ignoresSafeArea() }
    }

    private var header: some View {
        HStack {
            arrow("‹", tr("Previous month"), -1)
            Spacer()
            Text(month.title).font(.baskerville(27)).tightened(0.6).accessibilityAddTraits(.isHeader)
            Spacer()
            arrow("›", tr("Next month"), 1)
        }
        .padding(.vertical, metrics.h(2))
    }

    private func arrow(_ symbol: String, _ label: String, _ change: Int) -> some View {
        Button {
            model.month = month.adding(change)
            model.show(.journey())
        } label: {
            Text(symbol).font(.system(size: 26)).frame(width: 40, height: 44)
        }
        .accessibilityLabel(label)
    }

    private var calendar: some View {
        let lit = Set(model.journal.prayers(in: month).map(\.day))
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        return LazyVGrid(columns: columns, spacing: metrics.h(1)) {
            ForEach(Array(tr("SMTWTFS").enumerated()), id: \.offset) { _, letter in
                Text(String(letter)).font(.system(size: 12)).foregroundStyle(Color(0x947E66)).frame(height: 35)
            }
            .accessibilityHidden(true)
            ForEach(0..<month.leadingBlanks, id: \.self) { _ in Color.clear.frame(height: 35) }
            ForEach(month.days, id: \.self) { date in
                let isLit = lit.contains(date)
                Button { model.show(.journey(day: date)) } label: {
                    Text("\(date.day)")
                        .frame(maxWidth: .infinity)
                        .frame(height: 35)
                        .background { if isLit { Glow(blooms: bloom && date == Day()) } }
                }
                .opacity(isLit ? 1 : 0.72)
                .disabled(!isLit)
                .accessibilityLabel(date.formatted("MMMM d") + (isLit ? tr(", prayed") : ""))
                .accessibilityIdentifier(isLit ? "litDay" : "day")
            }
        }
    }

    @ViewBuilder private var summary: some View {
        let prayers = model.journal.prayers(in: month)
        Group {
            if prayers.isEmpty {
                VStack(spacing: 0) {
                    Icon.leaf.view(width: 44, line: 1.4).foregroundStyle(Color(0x947043)).padding(.bottom, 16)
                    Text(tr("A place to remember")).font(.baskerville(27)).tightened(0.6)
                    Text(tr("Days you pray will glow on the calendar."))
                        .font(.system(size: 14))
                        .foregroundStyle(Color(0x6A605C))
                        .padding(.top, 14)
                        .padding(.bottom, 24)
                    Button(tr("Today’s prayer")) { model.show(.today(stop: TimeOfDay.current)) }.buttonStyle(PillStyle())
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            } else {
                HStack(spacing: 0) {
                    stat(.calendar, Set(prayers.map(\.day)).count, tr("Days in prayer"))
                    Color(0xA59075, 0.22).frame(width: 1, height: 80)
                    stat(.heart, prayers.count, tr("Prayers"))
                }
            }
        }
        .padding(.vertical, metrics.h(3))
        .overlay(alignment: .top) { Color(0xA59075, 0.22).frame(height: 1) }
        .padding(.top, metrics.h(2))
    }

    private func stat(_ icon: Icon, _ value: Int, _ label: String) -> some View {
        VStack(spacing: 6) {
            icon.view(width: 25, line: 1.4).foregroundStyle(Color(0x947043))
            Text("\(value)").font(.georgia(32))
            Text(label).font(.system(size: 14))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var moments: some View {
        let found = model.journal.moments(in: month, on: day)
        if day == nil || !found.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text(tr("Prayers to remember"))
                    .font(.baskerville(27)).tightened(0.6).accessibilityAddTraits(.isHeader)
                let summary = day == nil ? month.summary(of: model.journal.moments) : nil
                if summary != nil || found.isEmpty {
                    Text(summary ?? tr("Prayers for life’s important moments will be kept here."))
                        .font(.system(size: 14))
                        .lineHeight(1.6, size: 14, natural: 1.2)
                        .foregroundStyle(Color(0x746F72))
                        .padding(.top, 14)
                }
                ForEach(found) { MomentRow(moment: $0, back: .journey(day: day)) }
            }
            .padding(.bottom, 30)
        }
    }

    @ViewBuilder private var reflections: some View {
        let found = model.journal.reflections(in: month, on: day)
        if found.isEmpty {
            Text(tr(day == nil
                ? "Your notes from “What happened today?” will appear here."
                : "No reflection saved for this day."))
                .font(.system(size: 14))
                .lineHeight(1.6, size: 14, natural: 1.2)
                .foregroundStyle(Color(0x746F72))
                .padding(.vertical, 14)
        }
        ForEach(found) { ReflectionRow(entry: $0, back: .journey(day: day)) }
    }

    private func textButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.system(size: 13))
            .foregroundStyle(Color(0x776B69))
            .padding(.vertical, 14)
    }
}

private struct Glow: View {
    let blooms: Bool
    @State private var phase = 0

    var body: some View {
        RadialGradient(
            stops: [
                .init(color: Color(0xFFF7DA), location: 0), .init(color: Color(0xFFDE9D, 0.5), location: 0.54),
                .init(color: Color(0xFFDE9D, 0), location: 0.74),
            ],
            center: .center, startRadius: 0, endRadius: 30
        )
        .clipShape(.circle)
        .frame(width: 44, height: 44)
        .keyframeAnimator(initialValue: 1.0, trigger: phase) { content, scale in
            content
                .scaleEffect(scale)
                .shadow(color: Color(0xFFD782, scale > 1 ? 1 : 0), radius: 22 * (scale - 1) / 0.18)
        } keyframes: { _ in
            CubicKeyframe(1.18, duration: 0.5)
            CubicKeyframe(1.0, duration: 0.8)
        }
        .onAppear { if blooms && !UIAccessibility.isReduceMotionEnabled { phase = 1 } }
    }
}

private struct ReflectionRow: View {
    let entry: JournalEntry
    let back: Route
    @Environment(AppModel.self) private var model
    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { isOpen.toggle() } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.day.formatted("EEE, MMMM d").uppercased())
                        .font(.system(size: 12, weight: .semibold))
                        .tracking(1)
                        .foregroundStyle(Color(0x905E3B))
                    if !isOpen {
                        Text(entry.note.count > 72 ? String(entry.note.prefix(72)) + "…" : entry.note)
                            .font(.system(size: 16))
                            .foregroundStyle(Color(0x403A43))
                    }
                }
                .multilineTextAlignment(.leading)
                .padding(.vertical, 17)
                .padding(.trailing, 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityHint(tr(isOpen ? "Hides the reflection" : "Shows the whole reflection"))
            if isOpen {
                Text(entry.note).font(.georgia(18)).lineHeight(1.45, size: 18).padding(.bottom, 20)
                if entry.prayer != nil {
                    Button(tr("View reflection & prayer")) { model.show(.savedReflection(entry.id, back: back)) }
                        .font(.system(size: 13))
                        .foregroundStyle(Color(0x776B69))
                        .padding(.bottom, 14)
                }
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .overlay(alignment: .topTrailing) {
            Button { model.confirmDelete(entry, then: back) } label: {
                Icon.trash.view(width: 19, line: 1.6).foregroundStyle(Color(0x936657)).frame(width: 44, height: 44)
            }
            .accessibilityLabel(tr("Delete reflection"))
            .padding(.top, 9)
            .padding(.trailing, 6)
        }
        .background(Color(0xFFFAF2, 0.8), in: .rect(cornerRadius: 19))
        .padding(.top, 15)
    }
}
