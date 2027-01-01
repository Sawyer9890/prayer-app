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

    static var voices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("en") }
            .sorted { ($0.name, $0.language) < ($1.name, $1.language) }
    }

    /// Time left for the listener to repeat a sentence.
    static func repeatPause(after sentence: String) -> Duration {
        .milliseconds(max(2600, sentence.split(whereSeparator: \.isWhitespace).count * 510))
    }

    func load(_ lines: [String]) {
        stop()
        self.lines = lines
        next = 0
    }

    func toggle() {
        if isReading {
            stop(message: "Paused · resumes from this sentence")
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
            if isReady { speakNext() } else { stop(message: "Voice unavailable. Try another voice.") }
        }
    }

    private func speakNext() {
        guard isReading else { return }
        guard next < lines.count else {
            next = 0
            stop()
            return
        }
        let utterance = AVSpeechUtterance(string: lines[next])
        utterance.voice = voiceID.flatMap(AVSpeechSynthesisVoice.init(identifier:))
            ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.86
        self.utterance = utterance
        current = next
        status = mode == .listen ? "Listening" : "Listen, then repeat"
        synthesizer.speak(utterance)
    }

    private func finished(_ id: ObjectIdentifier) {
        guard isReading, let utterance, ObjectIdentifier(utterance) == id else { return }
        let repeats = mode == .repeatAfterMe
        if repeats { status = "Your turn" }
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
            self.stop(message: "Paused · resumes from this sentence")
        }
    }
}
