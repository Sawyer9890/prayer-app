import SwiftUI

struct PlusView: View {
    let topic: String
    let close: Route
    let resume: Route
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics
    @State private var plan = PlusPlan.yearly
    @State private var isBuying = false
    @State private var problem: String?

    private let copy = AppContent.copy.plus

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                VStack(spacing: 0) {
                    comparison.padding(.vertical, 16)
                    HStack(spacing: 10) { ForEach(PlusPlan.allCases, id: \.self) { tier($0) } }
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 23)
                        .padding(.bottom, 16)
                    Button(plan.action, action: buy)
                        .buttonStyle(PillStyle(fill: Color(0x49396D), fillsWidth: true))
                        .disabled(isBuying)
                    if let problem {
                        Text(problem).font(.system(size: 13)).foregroundStyle(Color(0x973F30)).padding(.top, 13)
                    }
                    terms
                }
                .padding(.horizontal, metrics.w(5))
                .padding(.bottom, 20)
            }
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(Color(0x343348))
        .background { Color(0xFFFAF3).ignoresSafeArea() }
        .overlay(alignment: .top) {
            // Keeps text from scrolling under the clock.
            Color(0x1C1A3F).frame(height: 0).background { Color(0x1C1A3F).ignoresSafeArea(edges: .top) }
        }
        .overlay(alignment: .topTrailing) {
            Button { model.show(close) } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Color(0x151722, 0.38), in: .circle)
            }
            .accessibilityLabel(tr("Close"))
            .padding(.top, 12)
            .padding(.trailing, 15)
        }
    }

    private var hero: some View {
        VStack(spacing: 5) {
            Text("Selah Plus").font(.georgia(39)).tightened(1.4).accessibilityAddTraits(.isHeader)
            Text(topic == "Selah Plus" ? tr("More ways to pray") : topic).font(.georgia(18, italic: true))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.top, 26)
        .padding(.bottom, 17)
        .background { LinearGradient([(Color(0x171838, 0.2), 0), (Color(0x201C46, 0.67), 1)]) }
        .background { SceneStrip(index: 4) }
    }

    private var comparison: some View {
        Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
            row(Text(tr("Included")).bold(), Text(tr("Free")).bold(), Text("Plus"))
            ForEach(copy.benefits, id: \.title) { benefit in
                Color(0x272940, 0.075).frame(height: 1).gridCellUnsizedAxes(.horizontal)
                row(
                    Text(benefit.title),
                    Text(benefit.free ? "✓" : "—")
                        .foregroundStyle(benefit.free ? Color(0x343348) : Color(0xA49D97))
                        .accessibilityLabel(tr(benefit.free ? "Included in free" : "Not included in free")),
                    Text("✓").accessibilityLabel(tr("Included in Plus")))
            }
        }
        .font(.system(size: 14))
    }

    private func row(_ title: Text, _ free: some View, _ plus: some View) -> some View {
        GridRow {
            title.padding(.horizontal, 4).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading)
            free.frame(width: metrics.w(13))
            plus.fontWeight(.semibold)
                .foregroundStyle(Color(0x514085))
                .frame(width: metrics.w(13))
                .frame(maxHeight: .infinity)
                .background(Color(0xECE9F6))
        }
        .accessibilityElement(children: .combine)
    }

    private func tier(_ option: PlusPlan) -> some View {
        let isOn = plan == option
        return Button { plan = option } label: {
            VStack(spacing: 7) {
                Text(option.name).font(.system(size: 15, weight: .bold))
                Text(option.price).font(.system(size: 16, weight: .bold))
                Text(option.note).font(.system(size: 11))
            }
            .padding(.top, 16)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(isOn ? Color(0xEEEBFA) : .clear, in: .rect(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(isOn ? Color(0x63558E) : Color(0xC9C3BE), lineWidth: isOn ? 2 : 1)
            }
            .overlay(alignment: .top) {
                if option == .yearly {
                    Text(tr("Save 50%"))
                        .font(.system(size: 12))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4)
                        .background(Color(0x574880), in: .capsule)
                        .offset(y: -12)
                }
            }
        }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var terms: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(copy.termsTitle).bold()
            Text(plan.terms)
            Text(copy.cancellation)
        }
        .font(.system(size: 13))
        .lineHeight(1.5, size: 13, natural: 1.2)
        .foregroundStyle(Color(0x595663))
        .padding(.horizontal, 6)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Color(0xCCC5BB).frame(height: 1) }
        .padding(.top, 14)
    }

    private func buy() {
        isBuying = true
        problem = nil
        Task {
            defer { isBuying = false }
            do {
                try await model.plus.subscribe(to: plan)
                model.move(to: resume)
            } catch {
                problem = tr("Subscriptions aren’t available yet.")
            }
        }
    }
}
