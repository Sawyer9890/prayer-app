import AVFoundation
import Observation

/// Turning audio on and off can block for a while, so it happens away from the main thread, in order.
private actor SpeechAudio {
    static let shared = SpeechAudio()

    func activate() -> Bool {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
            try AVAudioSession.sharedInstance().setActive(true)
            return true
        } catch {
            return false
        }
    }

    func deactivate() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// Reads a prayer aloud one sentence at a time.
@MainActor @Observable
final class PrayerReader: NSObject {
    enum Mode: String, CaseIterable {
        case listen = "Listen"
        case repeatAfterMe = "Repeat after me"
    }

    /// The choices are kept while moving between prayers.
    var mode = Mode.listen
    var voiceID: String?

    private(set) var isReading = false
    private(set) var status = ""
    /// The sentence being read, or `nil` when nothing is.
    private(set) var current: Int?

    private var lines: [String] = []
    private var next = 0
    private var pause: Task<Void, Never>?
    private var utterance: AVSpeechUtterance?
    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Can take seconds the first time, so it must not run on the main thread.
    nonisolated static func voices(for language: AppLanguage) -> [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { voice($0, speaks: language) }
            .sorted { ($0.name, $0.language) < ($1.name, $1.language) }
    }

    private nonisolated static func voice(_ voice: AVSpeechSynthesisVoice, speaks language: AppLanguage) -> Bool {
        // Cantonese voices read the same text, but not in the Chinese most listeners expect.
        voice.language.hasPrefix("en") ? language == .english
            : language == .chinese && (voice.language.hasPrefix("zh-CN") || voice.language.hasPrefix("zh-TW"))
    }

    /// Time left for the listener to repeat a sentence.
    static func repeatPause(after sentence: String) -> Duration {
        let length = AppLanguage.of(sentence) == .english
            ? sentence.split(whereSeparator: \.isWhitespace).count * 510 : sentence.count * 300
        return .milliseconds(max(2600, length))
    }

    func load(_ lines: [String]) {
        stop()
        self.lines = lines
        next = 0
    }

    func toggle() {
        if isReading {
            stop(message: tr("Paused · resumes from this sentence"))
        } else {
            start()
        }
    }

    /// Applies a new mode or voice, continuing from the current sentence if it was reading.
    func settingsChanged() {
        let wasReading = isReading
        stop()
        if wasReading { start() }
    }

    func stop(message: String = "") {
        pause?.cancel()
        utterance = nil
        synthesizer.stopSpeaking(at: .immediate)
        if isReading {
            Task { await SpeechAudio.shared.deactivate() }
        }
        isReading = false
        current = nil
        status = message
    }

    private func start() {
        isReading = true
        pause = Task {
            let isReady = await SpeechAudio.shared.activate()
            guard !Task.isCancelled else { return }
            if isReady { speakNext() } else { stop(message: tr("Voice unavailable. Try another voice.")) }
        }
    }

    private func speakNext() {
        guard isReading else { return }
        guard next < lines.count else {
            next = 0
            stop()
            return
        }
        let language = AppLanguage.of(lines[next])
        // 祢, the "You" for God, sounds like 你, but voices can take it for the surname Mí.
        let utterance = AVSpeechUtterance(string: lines[next].replacingOccurrences(of: "祢", with: "你"))
        let chosen = voiceID.flatMap(AVSpeechSynthesisVoice.init(identifier:))
        utterance.voice = chosen.flatMap { Self.voice($0, speaks: language) ? $0 : nil }
            ?? AVSpeechSynthesisVoice(language: language.speech)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.86
        self.utterance = utterance
        current = next
        status = tr(mode == .listen ? "Listening" : "Listen, then repeat")
        synthesizer.speak(utterance)
    }

    private func finished(_ id: ObjectIdentifier) {
        guard isReading, let utterance, ObjectIdentifier(utterance) == id else { return }
        let repeats = mode == .repeatAfterMe
        if repeats { status = tr("Your turn") }
        let wait = repeats ? Self.repeatPause(after: lines[next]) : .milliseconds(320)
        pause = Task {
            try? await Task.sleep(for: wait)
            guard !Task.isCancelled else { return }
            next += 1
            speakNext()
        }
    }
}

extension PrayerReader: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.finished(id) }
    }

    /// A phone call or another app can cut the voice off without `stop` being called.
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in
            guard self.isReading, let current = self.utterance, ObjectIdentifier(current) == id else { return }
            self.stop(message: tr("Paused · resumes from this sentence"))
        }
    }
}
