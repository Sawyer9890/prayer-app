import SwiftUI

struct ExploreView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics

    var body: some View {
        GeometryReader { proxy in
            let header = metrics.h(12, 70...110)
            let gap = metrics.h(1.25)
            let cards = max(450, proxy.size.height - header - 12)
            let height = (cards - gap * 5) / 6
            ScrollView {
                VStack(spacing: 0) {
                    Text(tr("Prayers for every season"))
                        .font(.baskerville(metrics.w(7.2, 25...34)))
                        .tightened(0.6)
                        .frame(height: header)
                        .accessibilityAddTraits(.isHeader)
                    VStack(spacing: gap) {
                        ForEach(Array(AppContent.library.categories.enumerated()), id: \.element.id) { index, category in
                            Button { model.move(to: .category(index)) } label: {
                                card(category.title, index: index, height: height)
                            }
                        }
                    }
                    .padding(.bottom, 12)
                }
                .padding(.horizontal, metrics.w(5.4))
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
    }

    private func card(_ title: String, index: Int, height: CGFloat) -> some View {
        Text(title)
            .font(.baskerville(metrics.w(7, 26...32), italic: true))
            .foregroundStyle(.white)
            .shadow(color: Color(0x19233D), radius: 2.5, y: 1)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                LinearGradient(
                    [(Color(0x202440, 0.09), 0), (Color(0x13213E, 0.42), 0.5), (Color(0x2A203B, 0.06), 1)],
                    from: .leading, to: .trailing)
            }
            .background { SceneStrip(index: index) }
            .clipShape(.rect(cornerRadius: 18))
    }
}

/// One of the six pictures stacked in the "scenes" image, stretched to fill.
struct SceneStrip: View {
    let index: Int

    var body: some View {
        GeometryReader { proxy in
            Image("scenes")
                .resizable()
                .frame(width: proxy.size.width, height: proxy.size.height * 6)
                .offset(y: -proxy.size.height * CGFloat(index))
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Topics float around as bubbles that bounce off the edges and each other.
struct CategoryView: View {
    let index: Int
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var category: PrayerCategory { AppContent.library.categories[index] }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button { model.move(to: .explore) } label: {
                    Icon.chevron.view(width: 22, line: 1.6).frame(width: 42, height: 44)
                }
                .accessibilityLabel(tr("Back to categories"))
                Text(category.title).font(.georgia(32)).tightened(1.4).accessibilityAddTraits(.isHeader)
                Spacer()
            }
            .frame(height: 78)
            GeometryReader { proxy in
                BubbleField(size: proxy.size, count: category.topics.count, isPaused: reduceMotion) { topic, radius in
                    bubble(category.topics[topic], radius: radius, order: topic)
                }
            }
            .padding(.bottom, 16)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, metrics.w(5.4))
        .background { SilkBackground(index: index).ignoresSafeArea() }
    }

    private func bubble(_ topic: Prayer, radius: CGFloat, order: Int) -> some View {
        Button { model.openPrayer(topic, in: index) } label: {
            Text(topic.title)
                .font(.georgia(metrics.w(4.2, 14...19)))
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
                .shadow(color: Color(0x1F1739), radius: 2.5, y: 1)
                .padding(6)
                .frame(width: radius * 2, height: radius * 2)
                .background {
                    Circle()
                        .fill(LinearGradient(
                            [(.white.opacity(0.22), 0), (Color(0x292344, 0.22), 1)],
                            from: .topLeading, to: .bottomTrailing))
                        .overlay {
                            Circle().fill(RadialGradient(
                                colors: [.white.opacity(0.47), .white.opacity(0)],
                                center: UnitPoint(x: 0.3, y: 0.12), startRadius: 0, endRadius: radius * 0.68))
                        }
                        .overlay {
                            // A gradient, because blurring every bubble on every frame is slow.
                            Circle().fill(RadialGradient(
                                stops: [
                                    .init(color: Color(0xFFE8D4, 0), location: 0.6),
                                    .init(color: Color(0xFFE8D4, 0.1), location: 0.85),
                                    .init(color: Color(0xFFE8D4, 0.3), location: 1),
                                ],
                                center: .center, startRadius: 0, endRadius: radius))
                        }
                        .overlay { Circle().stroke(.white.opacity(0.6)) }
                }
                .contentShape(.circle)
        }
        .reveal(delay: Double(order) * 0.035, duration: 0.5, from: 35, scale: 0.55)
    }
}

private struct BubbleField<Bubble: View>: View {
    let isPaused: Bool
    let bubble: (Int, CGFloat) -> Bubble
    @State private var physics: BubblePhysics

    init(size: CGSize, count: Int, isPaused: Bool, @ViewBuilder bubble: @escaping (Int, CGFloat) -> Bubble) {
        self.isPaused = isPaused
        self.bubble = bubble
        _physics = State(initialValue: BubblePhysics(size: size, count: count))
    }

    var body: some View {
        TimelineView(.animation(paused: isPaused)) { timeline in
            let centers = physics.centers(at: timeline.date)
            ZStack {
                ForEach(centers.indices, id: \.self) { index in
                    bubble(index, physics.radius).position(centers[index])
                }
            }
        }
    }
}

/// Not observable on purpose: the timeline asks for new positions every frame.
final class BubblePhysics {
    private struct Body {
        var position: CGPoint
        var velocity: CGVector
    }

    let size: CGSize
    let radius: CGFloat
    private var bodies: [Body]
    private var last: Date?

    init(size: CGSize, count: Int) {
        self.size = size
        radius = max(1, min(size.width / 6.6, size.height / 8.7))
        bodies = (0..<count).map { index in
            Body(
                position: CGPoint(
                    x: size.width * (index.isMultiple(of: 2) ? 0.29 : 0.71),
                    y: size.height * (0.125 + 0.25 * CGFloat(index / 2))),
                velocity: CGVector(dx: cos(Double(index) * 2) * 0.42, dy: sin(Double(index) * 2) * 0.42))
        }
    }

    func centers(at date: Date) -> [CGPoint] {
        // Speeds are per 1/60 s. Long gaps, such as returning to the app, count as two frames.
        let elapsed = last.map { date.timeIntervalSince($0) * 60 } ?? 0
        last = date
        step(CGFloat(min(2, max(0, elapsed))))
        return bodies.map(\.position)
    }

    func step(_ frames: CGFloat) {
        for a in bodies.indices {
            bodies[a].position.x += bodies[a].velocity.dx * frames
            bodies[a].position.y += bodies[a].velocity.dy * frames
            for b in bodies.indices where b != a { collide(a, b) }
            keepInside(a)
        }
    }

    private func collide(_ a: Int, _ b: Int) {
        var x = bodies[b].position.x - bodies[a].position.x
        var y = bodies[b].position.y - bodies[a].position.y
        let distance = max(hypot(x, y), 0.001)
        let contact = radius * 2 + 2
        guard distance < contact else { return }
        x /= distance
        y /= distance
        let push = (contact - distance) / 2
        bodies[a].position.x -= push * x
        bodies[a].position.y -= push * y
        bodies[b].position.x += push * x
        bodies[b].position.y += push * y
        let impulse = max(
            0,
            (bodies[a].velocity.dx - bodies[b].velocity.dx) * x
                + (bodies[a].velocity.dy - bodies[b].velocity.dy) * y)
        bodies[a].velocity.dx -= impulse * x
        bodies[a].velocity.dy -= impulse * y
        bodies[b].velocity.dx += impulse * x
        bodies[b].velocity.dy += impulse * y
    }

    private func keepInside(_ a: Int) {
        let right = size.width - radius, bottom = size.height - radius
        if bodies[a].position.x < radius || bodies[a].position.x > right {
            bodies[a].velocity.dx *= -1
            bodies[a].position.x = max(radius, min(right, bodies[a].position.x))
        }
        if bodies[a].position.y < radius || bodies[a].position.y > bottom {
            bodies[a].velocity.dy *= -1
            bodies[a].position.y = max(radius, min(bottom, bodies[a].position.y))
        }
    }
}

/// Soft folds of colored light, one palette per category.
private struct SilkBackground: View {
    let index: Int

    private static let palettes: [(UInt32, UInt32, UInt32)] = [
        (0xB95558, 0xFFB078, 0xFFF0B4), (0x29669A, 0x64D9EF, 0xE1FFFA), (0x6B50AD, 0xE3A2ED, 0xFFE5F8),
        (0x167770, 0x85D6B7, 0xFFF7B5), (0xC04475, 0xFFAB83, 0xFFF3A8), (0x404EAA, 0x96A8FF, 0xF0E5FF),
    ]

    /// It is all blur, so it is drawn small and enlarged, which is far less work.
    private static let reduction: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            drawing
                .frame(width: proxy.size.width / Self.reduction, height: proxy.size.height / Self.reduction)
                .drawingGroup()
                .scaleEffect(Self.reduction * 1.12)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .clipped()
        .accessibilityHidden(true)
    }

    private var drawing: some View {
        let (deep, light, thread) = Self.palettes[index]
        return Canvas { context, size in
            let sx = size.width / 400, sy = size.height / 112
            func fold(_ layer: GraphicsContext) {
                for group in 0..<3 {
                    for line in 0..<48 {
                        let h = Double(line) / 47
                        let u = Double(group) * 1.8 + Double(index) * 1.2
                        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * sx, y: y * sy) }
                        var path = Path()
                        path.move(to: point(-10, 55 + cos(u) * 55 + h * 30))
                        path.addCurve(
                            to: point(420, 50 + 60 * sin(u) + h * 90),
                            control1: point(90, 130 * sin(u) + h * 90),
                            control2: point(260, 50 + 100 * cos(u) - h * 125))
                        layer.stroke(
                            path, with: .color(Color(thread, 0.035 + h * h * 0.11)),
                            lineWidth: (line % 7 == 0 ? 0.45 : 1.6) * (sx + sy) / 2)
                    }
                }
            }
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color(light), location: 0), .init(color: Color(deep), location: 0.52),
                        .init(color: Color(light), location: 1),
                    ]),
                    startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height * 0.35)))
            var soft = context
            soft.opacity = 0.68
            soft.addFilter(.blur(radius: 24 / Self.reduction))
            soft.drawLayer { fold($0) }
            fold(context)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(deep, 0.19)))
        }
        .blur(radius: 12 / Self.reduction)
    }
}
