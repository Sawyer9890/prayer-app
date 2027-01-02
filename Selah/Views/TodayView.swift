import SwiftUI

/// A vertical dial of the day's five prayers, ending with the reflection.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Which stop is centered, as a fraction while scrolling.
    @State private var progress: CGFloat
    @State private var pressed: Int?
    @State private var timeOfDay = TimeOfDay.current
    @State private var day = Day()

    private let clock = Timer.publish(every: 15, on: .main, in: .common).autoconnect()

    private let firstStop: Int

    init(stop: Int) {
        firstStop = stop
        _progress = State(initialValue: CGFloat(stop))
    }

    private var stops: [(title: String, subtitle: String)] {
        let library = AppContent.library
        return library.today.map { ($0.title, $0.subtitle) }
            + [(library.reflection.title, library.reflection.subtitle)]
    }

    var body: some View {
        GeometryReader { proxy in
            let height = proxy.size.height
            let step = height * 0.28
            ZStack(alignment: .top) {
                ScrollViewReader { scroller in
                    dial(height: height, step: step, scroller: scroller)
                        .onAppear { scroller.scrollTo(firstStop, anchor: .center) }
                        .onReceive(clock) { _ in
                            day = Day()
                            // Follow the clock if the app stays open into the next part of the day.
                            if TimeOfDay.current != timeOfDay {
                                timeOfDay = TimeOfDay.current
                                scroll(to: timeOfDay, with: scroller)
                            }
                        }
                }
                    .mask {
                        LinearGradient([
                            (.clear, 0), (.clear, 0.13), (.black, 0.25), (.black, 0.83), (.clear, 1),
                        ])
                    }
                date.padding(.top, height * 0.06)
            }
            // Stops further down must not catch taps meant for the tab bar.
            .contentShape(Rectangle())
            .clipped()
        }
        .background { background.ignoresSafeArea() }
    }

    private func dial(height: CGFloat, step: CGFloat, scroller: ScrollViewProxy) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(stops.enumerated()), id: \.offset) { index, stop in
                    Button { tap(index, scroller) } label: { moment(index, stop.title, stop.subtitle, height, step) }
                        .frame(height: step)
                        .id(index)
                }
            }
            .scrollTargetLayout()
            .background(alignment: .top) {
                Ribbon(glow: min(metrics.w(92), metrics.h(46)))
                    .frame(height: step * CGFloat(stops.count - 1))
                    .offset(y: step / 2)
            }
            .background {
                GeometryReader { content in
                    Color.clear.onChange(of: content.frame(in: .named("dial")).minY) { _, top in
                        progress = (height * 0.36 - top) / step
                    }
                }
            }
        }
        .coordinateSpace(.named("dial"))
        .contentMargins(.vertical, height * 0.36, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
        .scrollIndicators(.hidden)
    }

    private func moment(_ index: Int, _ title: String, _ subtitle: String, _ height: CGFloat, _ step: CGFloat)
        -> some View {
        let isLast = index == stops.count - 1
        return VStack(spacing: 12) {
            Text(title)
                .font(.baskerville(isLast ? metrics.w(9, 30...38) : metrics.w(11, 35...50)))
                .tightened(1.6)
                .frame(maxWidth: isLast ? metrics.w(68) : nil)
                .scaleEffect(pressed == index ? 1.16 : 1)
            Text(subtitle)
                .font(.baskerville(19, italic: true))
                .visualEffect { content, proxy in
                    content.opacity(max(0, 1 - 2 * Self.distance(proxy, height, step)))
                }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .visualEffect { content, proxy in
            let distance = Self.distance(proxy, height, step)
            return content
                .opacity(1 - 0.56 * distance)
                .blur(radius: 1.4 * distance)
                .scaleEffect(1 - 0.36 * distance)
        }
    }

    /// 0 when centered, rising to 1 a full stop away.
    private nonisolated static func distance(_ proxy: GeometryProxy, _ height: CGFloat, _ step: CGFloat) -> CGFloat {
        min(1, abs(proxy.frame(in: .named("dial")).midY - height / 2) / step)
    }

    private var date: some View {
        VStack(spacing: 10) {
            Text(day.formatted("EEEE").uppercased()).font(.system(size: 12)).tracking(3)
            Text(day.formatted("MMMM d")).font(.baskerville(metrics.w(7.2, 25...34))).tightened(0.6)
        }
        .foregroundStyle(.white)
        .shadow(color: Color(0x404058, 0.4), radius: 2, y: 1)
        .allowsHitTesting(false)
    }

    private var background: some View {
        ZStack {
            LinearGradient(
                [(Color(0x8FA7BC), 0), (Color(0xF5D3B7), 0.44), (Color(0xF0B68D), 0.67), (Color(0x8E8FA6), 1)],
                from: UnitPoint(x: 0.3, y: 0), to: UnitPoint(x: 0.7, y: 1))
            EllipticalGradient(
                [(Color(0xFFFBE6), 0), (Color(0xFFFBE6, 0), 0.4)], center: UnitPoint(x: 0.46, y: 0.52), radius: 0.75)
            // Evening falls as the dial moves towards Bedtime.
            ZStack {
                LinearGradient([(Color(0x596482), 0), (Color(0xDFA994), 0.6), (Color(0x68617D), 1)])
                EllipticalGradient([(Color(0xFFE8C8), 0), (Color(0xDFBDAA), 0.28), (Color(0xDFBDAA, 0), 0.65)])
            }
            .opacity(min(1, max(0, progress / 4)))
        }
    }

    private func scroll(to index: Int, with scroller: ScrollViewProxy) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.45)) { scroller.scrollTo(index, anchor: .center) }
    }

    private func tap(_ index: Int, _ scroller: ScrollViewProxy) {
        guard abs(progress - CGFloat(index)) < 0.06 else { return scroll(to: index, with: scroller) }
        if !reduceMotion {
            withAnimation(.easeOut(duration: 0.18)) { pressed = index }
        }
        let library = AppContent.library
        if index < library.today.count {
            let prayers = model.daily.prayers(on: Day(), language: AppLanguage.current.rawValue)
            model.move(to: .prayer(PrayerRequest(prayers[index]), back: .today(stop: index)))
        } else {
            model.move(to: model.todaysReflection)
        }
    }
}

/// The band of light that winds from one stop to the next.
private struct Ribbon: View {
    let glow: CGFloat

    var body: some View {
        Canvas { context, size in
            let light = Gradient(stops: [
                .init(color: .white.opacity(0.2), location: 0),
                .init(color: Color(0xFFFDE7), location: 0.5),
                .init(color: Color(0xFFEFBD, 0.25), location: 1),
            ])
            for strand in 0..<26 {
                let isCore = strand == 12
                let sway = CGFloat(54 + strand * 4) * 2 * size.width / 400
                let segment = size.height / 5
                var path = Path()
                path.move(to: CGPoint(x: size.width / 2, y: 0))
                for index in 0..<5 {
                    let top = segment * CGFloat(index)
                    path.addQuadCurve(
                        to: CGPoint(x: size.width / 2, y: top + segment),
                        control: CGPoint(x: size.width / 2 + (index % 2 == 0 ? -sway : sway), y: top + segment / 2))
                }
                var layer = context
                layer.opacity = isCore ? 0.76 : 0.22
                if isCore { layer.addFilter(.blur(radius: 9)) }
                let bounds = path.boundingRect
                layer.stroke(
                    path,
                    with: .linearGradient(
                        light, startPoint: CGPoint(x: bounds.minX, y: 0), endPoint: CGPoint(x: bounds.maxX, y: 0)),
                    lineWidth: isCore ? 34 : 1.3)
            }
        }
        .overlay(alignment: .top) { halo.offset(y: -glow / 2) }
        .overlay(alignment: .bottom) { halo.offset(y: glow / 2) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var halo: some View {
        RadialGradient(
            stops: [
                .init(color: Color(0xFFFDF5, 0.8), location: 0),
                .init(color: Color(0xFFFDF4, 0.38), location: 0.47),
                .init(color: Color(0xFFFDF4, 0), location: 1),
            ],
            center: .center, startRadius: 0, endRadius: glow / 2
        )
        .frame(width: glow, height: glow)
    }
}
