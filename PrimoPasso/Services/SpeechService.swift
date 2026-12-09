import AVFoundation
import Observation

/// Which spoken batch is current. Pure, so the stale-callback rule is unit-tested.
/// A batch is the list of utterances for one tap of "Let the phone say it".
struct SpeechBatch: Equatable {
    private(set) var ids: [ObjectIdentifier] = []
    var isSpeaking: Bool { !ids.isEmpty }

    mutating func start(_ ids: [ObjectIdentifier]) { self.ids = ids }
    mutating func stop() { ids = [] }

    /// A finished utterance ends the batch only if it is the current batch's last one.
    mutating func finished(_ id: ObjectIdentifier) { if id == ids.last { ids = [] } }
    /// A cancellation from an older batch (delivered late) is ignored.
    mutating func cancelled(_ id: ObjectIdentifier) { if ids.contains(id) { ids = [] } }
}

/// "Let the phone say it": reads the situation card aloud with a built-in system voice.
/// Optional and secondary to the visible text. Works offline with voices that ship with iOS;
/// if no English voice is installed, the button is simply not shown.
@MainActor @Observable
final class SpeechService: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private var batch = SpeechBatch()
    var isSpeaking: Bool { batch.isSpeaking }

    /// Prefer British English to match the app's English; fall back to any English voice.
    let voice: AVSpeechSynthesisVoice? = AVSpeechSynthesisVoice(language: "en-GB")
        ?? AVSpeechSynthesisVoice.speechVoices().first { $0.language.hasPrefix("en") }

    var isAvailable: Bool { voice != nil }

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func toggle(_ sentences: [String]) {
        if isSpeaking { stop(); return }
        guard let voice else { return }
        // Spoken audio plays even with the ring/silent switch on: the student tapped "say it" at a counter.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        let utterances = sentences.map { s in
            let u = AVSpeechUtterance(string: s)
            u.voice = voice
            u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.85   // a little slower, for a counter
            u.postUtteranceDelay = 0.35
            return u
        }
        batch.start(utterances.map(ObjectIdentifier.init))
        utterances.forEach(synthesizer.speak)
    }

    func stop() {
        batch.stop()
        synthesizer.stopSpeaking(at: .immediate)
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        // Keep the utterance alive until handled, so its identity cannot be reused by a newer one.
        nonisolated(unsafe) let utterance = u
        Task { @MainActor in withExtendedLifetime(utterance) { self.batch.finished(ObjectIdentifier(utterance)) } }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        nonisolated(unsafe) let utterance = u
        Task { @MainActor in withExtendedLifetime(utterance) { self.batch.cancelled(ObjectIdentifier(utterance)) } }
    }
}
