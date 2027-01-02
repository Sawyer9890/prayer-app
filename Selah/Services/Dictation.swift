import AVFoundation
import Observation
import Speech

/// Voice input for the reflection.
@MainActor @Observable
final class Dictation {
    private(set) var isRecording = false
    private(set) var message: String?

    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var session = 0

    /// `onText` receives everything heard so far, each time it changes.
    func start(onText: @escaping @MainActor (String) -> Void) async {
        guard !isRecording else { return }
        session += 1
        let session = session
        isRecording = true
        message = nil

        guard await Self.isAllowed() else {
            if session == self.session {
                finish(message: tr("Dictation unavailable. Check microphone access or type here."))
            }
            return
        }
        // The user may have left or tapped stop while the permission alert was up.
        guard session == self.session, isRecording else { return }
        let locale = Locale(identifier: AppLanguage.current.speech)
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable else {
            return finish(message: tr("Dictation unavailable here. Try your keyboard microphone."))
        }

        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audio.setActive(true, options: .notifyOthersOnDeactivation)

            let engine = AVAudioEngine()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.addsPunctuation = true
            guard Self.connect(engine, to: request) else {
                return finish(message: tr("Microphone unavailable."))
            }
            self.engine = engine
            self.request = request
            task = Self.recognize(request, with: recognizer) { [weak self] text, isDone in
                guard let self, session == self.session else { return }
                if let text { onText(text) }
                if isDone { self.finish(message: nil) }
            }
            engine.prepare()
            try engine.start()
            message = tr("Listening… Tap to stop.")
        } catch {
            finish(message: tr("Microphone unavailable."))
        }
    }

    /// Stops listening. Words still being recognized are kept.
    func stop() {
        guard isRecording else { return }
        guard let request else { return cancel() }
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        request.endAudio()
    }

    /// Stops listening and drops anything that hasn't arrived yet.
    func cancel() {
        session += 1
        task?.cancel()
        finish(message: nil)
    }

    private func finish(message: String?) {
        guard isRecording else { return }
        if let engine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        engine = nil
        request = nil
        task = nil
        isRecording = false
        self.message = message
    }

    // The system calls the closures below on its own threads, so they are created outside the main actor.

    private nonisolated static func isAllowed() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    private nonisolated static func connect(
        _ engine: AVAudioEngine, to request: SFSpeechAudioBufferRecognitionRequest
    ) -> Bool {
        let format = engine.inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return false }
        engine.inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        return true
    }

    private nonisolated static func recognize(
        _ request: SFSpeechAudioBufferRecognitionRequest, with recognizer: SFSpeechRecognizer,
        update: @escaping @MainActor (String?, Bool) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let text = result?.bestTranscription.formattedString
            let isDone = error != nil || result?.isFinal == true
            Task { @MainActor in update(text, isDone) }
        }
    }
}
