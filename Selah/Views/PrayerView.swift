import AVFoundation
import SwiftUI

struct BackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Icon.back.view(width: 20).foregroundStyle(Color(0x71685C)).frame(width: 46, height: 52)
        }
        .accessibilityLabel(tr("Go back"))
    }
}

struct PrayerView: View {
    let request: PrayerRequest
    let back: Route
    @Environment(AppModel.self) private var model
    @Environment(\.metrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var textSize: CGFloat { metrics.w(5.35, 20...24) }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    BackButton { model.move(to: back) }
                    paper.frame(maxWidth: .infinity, minHeight: metrics.height - 80, alignment: .top)
                        .background {
                            LinearGradient(
                                [(Color(0xFFFDF6, 0.74), 0), (Color(0xFFFAF3, 0.66), 1)],
                                from: .topLeading, to: .bottomTrailing
                            )
                            .clipShape(.rect(cornerRadius: 32))
                            .shadow(color: Color(0x563D29, 0.06), radius: 16, y: 10)
                        }
                        .overlay { RoundedRectangle(cornerRadius: 32).stroke(.white.opacity(0.66)) }
                }
                .padding(.horizontal, metrics.w(5))
                .padding(.top, 4)
                .padding(.bottom, 18)
            }
            .coordinateSpace(.named("page"))
            .scrollIndicators(.hidden)
            .onChange(of: model.reader.current) { _, line in
                guard let line, request.lines.count > 1 else { return }
                let position = CGFloat(line) / CGFloat(request.lines.count - 1)
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.4)) {
                    scroll.scrollTo("words", anchor: UnitPoint(x: 0.5, y: position))
                }
            }
        }
        .background { Backdrop.paper.ignoresSafeArea() }
        .onAppear { model.reader.load(request.lines) }
        .onDisappear { model.reader.stop() }
    }

    private var paper: some View {
        VStack(spacing: 0) {
            Text(request.title)
                .font(.baskerville(metrics.w(9, 31...43)))
                .tightened(1)
                .accessibilityAddTraits(.isHeader)
                .reveal(duration: 0.5, from: metrics.h(17), scale: 1.16)
            Group {
                if model.plus.isActive {
                    PlayerBar(language: .of(request.lines.first ?? ""))
                        .padding(.top, 24)
                        // Stays in reach at the top while the prayer scrolls underneath.
                        .visualEffect { content, proxy in
                            content.offset(y: max(0, 5 - proxy.frame(in: .named("page")).minY))
                        }
                        .zIndex(3)
                } else {
                    lockedVoice.padding(.top, 22)
                }
                Text(model.reader.status)
                    .font(.system(size: 13))
                    .foregroundStyle(Color(0x825538))
                    .frame(minHeight: 32)
                words.id("words").reveal(delay: 0.15)
                Button(tr("Amen")) { model.amen(request, back: back) }
                    .buttonStyle(PillStyle(fill: Color(0x504B60)))
                    .padding(.top, 26)
                    .reveal(delay: 0.15)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, metrics.h(4))
        .padding(.horizontal, metrics.w(6))
    }

    private var words: some View {
        let lines = request.lines
        var body = AttributedString()
        for (index, line) in lines.enumerated() where index > 0 && index < lines.count - 1 {
            var sentence = AttributedString(line)
            if index == model.reader.current { sentence.backgroundColor = Color(0xF9E3BB) }
            body += sentence + AttributedString(AppLanguage.of(line).sentenceSpace)
        }
        return VStack(spacing: 12) {
            edge(0)
            Text(body)
                .font(.baskerville(textSize))
                .lineHeight(1.55, size: textSize)
                .fixedSize(horizontal: false, vertical: true)
            edge(lines.count - 1)
        }
        .foregroundStyle(Color(0x4D4645))
        .padding(.vertical, 12)
    }

    private func edge(_ index: Int) -> some View {
        Text(request.lines[index])
            .font(.baskerville(textSize, italic: true))
            .background(index == model.reader.current ? Color(0xF9E3BB) : .clear, in: .rect(cornerRadius: 5))
    }

    private var lockedVoice: some View {
        Button {
            let here = Route.prayer(request, back: back)
            model.move(to: .plus(topic: tr("Listen & repeat"), close: here, resume: here))
        } label: {
            HStack(spacing: 10) {
                Icon.lock.view(width: 17)
                Text(tr("Listen & repeat"))
                Text(tr("PLUS")).font(.system(size: 11, weight: .semibold)).tracking(1)
            }
            .foregroundStyle(Color(0x4B465B))
            .padding(.horizontal, 17)
            .padding(.vertical, 12)
            .background(Color(0xF0E7DE), in: .capsule)
        }
    }
}

private struct PlayerBar: View {
    @Environment(AppModel.self) private var model
    /// The prayer's language, which differs from the app's if that was changed after it was saved.
    let language: AppLanguage
    @State private var voices: [AVSpeechSynthesisVoice] = []

    var body: some View {
        @Bindable var reader = model.reader
        HStack(spacing: 6) {
            Button { reader.toggle() } label: {
                Image(systemName: reader.isReading ? "pause.fill" : "play.fill")
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(Color(0x595368), in: .circle)
            }
            .accessibilityLabel(tr(reader.isReading ? "Pause prayer" : "Play prayer"))
            Menu {
                Picker(tr("Listening mode"), selection: $reader.mode) {
                    ForEach(PrayerReader.Mode.allCases, id: \.self) { Text(tr($0.rawValue)).tag($0) }
                }
            } label: { choice(tr(reader.mode.rawValue)) }
                .accessibilityLabel(tr("Listening mode"))
            Color(0x85735E, 0.27).frame(width: 1, height: 22)
            Menu {
                Picker(tr("Voice"), selection: $reader.voiceID) {
                    Text(tr("Voice")).tag(String?.none)
                    ForEach(voices, id: \.identifier) { voice in
                        Text("\(voice.name) · \(voice.language)").tag(String?.some(voice.identifier))
                    }
                }
            } label: { choice(voices.first { $0.identifier == reader.voiceID }?.name ?? tr("Voice")) }
                .accessibilityLabel(tr("Voice"))
        }
        .padding(6)
        .background(Color(0xF4EADE), in: .capsule)
        .overlay { Capsule().stroke(.white.opacity(0.6)) }
        .task {
            let language = language
            voices = await Task.detached { PrayerReader.voices(for: language) }.value
        }
        .onChange(of: reader.mode) { reader.settingsChanged() }
        .onChange(of: reader.voiceID) { reader.settingsChanged() }
    }

    private func choice(_ text: String) -> some View {
        HStack(spacing: 4) {
            Text(text).lineLimit(1)
            Spacer(minLength: 0)
            Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
        }
        .font(.system(size: 14))
        .foregroundStyle(Color(0x504D49))
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, minHeight: 42)
        .contentShape(Rectangle())
    }
}
