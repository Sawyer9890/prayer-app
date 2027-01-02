import SwiftUI

extension Color {
    /// `0xRRGGBB`
    init(_ hex: UInt32, _ opacity: Double = 1) {
        self.init(
            .sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }

    static let ink = Color(0x383947)
}

extension Font {
    static func baskerville(_ size: CGFloat, italic: Bool = false) -> Font {
        .custom(italic ? "Baskerville-Italic" : "Baskerville", size: size)
    }

    static func georgia(_ size: CGFloat, italic: Bool = false) -> Font {
        .custom(italic ? "Georgia-Italic" : "Georgia", size: size)
    }
}

/// The size of the screen inside the safe area. Most of the design is proportional to it.
struct Metrics: Equatable {
    var width: CGFloat = 390
    var height: CGFloat = 763

    func w(_ percent: CGFloat) -> CGFloat { width * percent / 100 }
    func h(_ percent: CGFloat) -> CGFloat { height * percent / 100 }

    /// A percentage of the width or height, kept within a range.
    func w(_ percent: CGFloat, _ range: ClosedRange<CGFloat>) -> CGFloat {
        min(max(w(percent), range.lowerBound), range.upperBound)
    }

    func h(_ percent: CGFloat, _ range: ClosedRange<CGFloat>) -> CGFloat {
        min(max(h(percent), range.lowerBound), range.upperBound)
    }
}

extension EnvironmentValues {
    @Entry var metrics = Metrics()
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .onChange(of: configuration.isPressed) { _, now in NSLog("DIAG pressed %d", now ? 1 : 0) }
    }
}

struct PillStyle: ButtonStyle {
    var fill = Color(0x414153)
    var text = Color.white
    var fillsWidth = false
    var disabledOpacity = 0.45
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.metrics) private var metrics

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15))
            .foregroundStyle(text)
            .padding(.horizontal, 24)
            .frame(minWidth: metrics.w(56), maxWidth: fillsWidth ? .infinity : nil, minHeight: 52)
            .background(fill, in: .capsule)
            .contentShape(.capsule)
            .opacity(isEnabled ? 1 : disabledOpacity)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

extension LinearGradient {
    init(_ stops: [(Color, CGFloat)], from start: UnitPoint = .top, to end: UnitPoint = .bottom) {
        self.init(stops: stops.map { .init(color: $0.0, location: $0.1) }, startPoint: start, endPoint: end)
    }
}

extension EllipticalGradient {
    init(_ stops: [(Color, CGFloat)], center: UnitPoint = .center, radius: CGFloat = 0.707) {
        self.init(
            stops: stops.map { .init(color: $0.0, location: $0.1) }, center: center,
            startRadiusFraction: 0, endRadiusFraction: radius)
    }
}

/// Backgrounds shared by several screens.
enum Backdrop {
    static var full: some View {
        LinearGradient([(Color(0xFFF9EC), 0), (Color(0xECEAF3), 1)], from: .topLeading, to: .bottomTrailing)
    }

    static var page: some View {
        LinearGradient(
            [(Color(0xF9F5EC), 0), (Color(0xF3EEE7), 0.6), (Color(0xE7E6EC), 1)],
            from: UnitPoint(x: 0.2, y: 0), to: UnitPoint(x: 0.8, y: 1))
    }

    static var paper: some View {
        ZStack {
            LinearGradient(
                [(Color(0xF7F2E9), 0), (Color(0xF5EDE4), 0.55), (Color(0xDADCE8), 1)],
                from: UnitPoint(x: 0.25, y: 0), to: UnitPoint(x: 0.75, y: 1))
            EllipticalGradient(
                [(Color(0xFFE5C9), 0), (Color(0xFFE5C9, 0), 0.52)], center: UnitPoint(x: 0.2, y: 0), radius: 1.27)
        }
    }

    static var reflection: some View {
        ZStack {
            Color(0xF6EFE7)
            EllipticalGradient(
                [(Color(0xFFE3B8), 0), (Color(0xFFE3B8, 0), 0.53)], center: UnitPoint(x: 0.3, y: 0.1), radius: 1.15)
        }
    }

    static func sky(_ shade: LinearGradient) -> some View {
        // The picture is an overlay so that its size doesn't affect the layout.
        Color.clear
            .overlay { Image("sky").resizable().scaledToFill() }
            .overlay(shade)
            .clipped()
    }
}

/// Fades and slides content in, unless Reduce Motion is on.
struct Reveal: ViewModifier {
    var delay = 0.0
    var duration = 0.4
    var from: CGFloat = 9
    var scale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    func body(content: Content) -> some View {
        let isVisible = isShown || reduceMotion
        content
            .opacity(isVisible ? 1 : 0)
            .scaleEffect(isVisible ? 1 : scale)
            .offset(y: isVisible ? 0 : from)
            .onAppear {
                withAnimation(.easeOut(duration: duration).delay(delay)) { isShown = true }
            }
    }
}

extension View {
    func reveal(delay: Double = 0, duration: Double = 0.4, from: CGFloat = 9, scale: CGFloat = 1) -> some View {
        modifier(Reveal(delay: delay, duration: duration, from: from, scale: scale))
    }

    /// Brings the letters of a large title closer together. Chinese characters already fill their space.
    func tightened(_ amount: CGFloat) -> some View {
        tracking(AppLanguage.current == .english ? -amount : 0)
    }

    /// Matches CSS line-height, which measures from baseline to baseline.
    func lineHeight(_ multiple: CGFloat, size: CGFloat, natural: CGFloat = 1.14) -> some View {
        lineSpacing(max(0, (multiple - natural) * size))
    }
}

/// Lays children out left to right, wrapping to new lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = 7

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let origins = arrange(subviews, width: bounds.width).origins
        for (view, origin) in zip(subviews, origins) {
            view.place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (origins: [CGPoint], size: CGSize) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0, x + size.width > width {
                x = 0
                y += row + spacing
                row = 0
            }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            row = max(row, size.height)
            widest = max(widest, x - spacing)
        }
        return (origins, CGSize(width: widest, height: y + row))
    }
}
