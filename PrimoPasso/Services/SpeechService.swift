import AVFoundation
import Observation

/// "Let the phone say it": reads the situation card aloud with a built-in system voice.
/// Optional and secondary to the visible text. Works offline with voices that ship with iOS;
/// if no English voice is installed, the button is simply not shown.
@MainActor @Observable
final class SpeechService: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private(set) var isSpeaking = false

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
        for s in sentences {
            let u = AVSpeechUtterance(string: s)
            u.voice = voice
            u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.85   // a little slower, for a counter
            u.postUtteranceDelay = 0.35
            synthesizer.speak(u)
        }
        isSpeaking = true
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in if !self.synthesizer.isSpeaking { self.isSpeaking = false } }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}
