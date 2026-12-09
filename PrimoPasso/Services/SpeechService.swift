import AVFoundation
import Observation

/// Which spoken batch is current. Pure, so the stale-callback rule is unit-tested.
/// A batch is the list of utterances for one tap of "Read aloud in English".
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

/// "Read aloud in English": reads the situation card aloud with a built-in system voice.
/// Optional and secondary to the visible text. Works offline with voices that ship with iOS;
/// if no English voice is installed, the button is simply not shown.
///
/// Audio lifecycle (deliberate, not implicit):
/// - A tap configures and activates the session (`.playback` / `.spokenAudio`, so it plays with the
///   silent switch on). If that fails, nothing is spoken and `failure` says so.
/// - Stop, the last sentence finishing, an interruption, or the screen closing ends the batch and
///   deactivates the session, letting other audio resume.
/// - `.duckOthers` lowers other audio while speaking. Needs testing on a device with VoiceOver.
@MainActor @Observable
final class SpeechService: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private var batch = SpeechBatch()
    var isSpeaking: Bool { batch.isSpeaking }
    /// Set when the voice could not start. Shown under the button; cleared on the next try.
    private(set) var failure: String?
    /// Holds the interruption observer so the nonisolated `deinit` can remove it.
    private let interruption = ObserverToken()

    /// Prefer British English to match the app's English; fall back to any English voice.
    let voice: AVSpeechSynthesisVoice? = AVSpeechSynthesisVoice(language: "en-GB")
        ?? AVSpeechSynthesisVoice.speechVoices().first { $0.language.hasPrefix("en") }

    var isAvailable: Bool { voice != nil }

    override init() {
        super.init()
        synthesizer.delegate = self
        interruption.token = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                .flatMap(AVAudioSession.InterruptionType.init(rawValue:)) == .began
            // A phone call or another app took the audio: the button must not keep saying "Stop".
            if began { MainActor.assumeIsolated { self?.stop() } }
        }
    }

    deinit {
        if let token = interruption.token { NotificationCenter.default.removeObserver(token) }
    }

    func toggle(_ sentences: [String]) {
        if isSpeaking { stop(); return }
        guard let voice else { return }
        failure = nil
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            failure = "The voice could not start. The text on screen is the same."
            return
        }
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
        let wasSpeaking = batch.isSpeaking
        batch.stop()
        synthesizer.stopSpeaking(at: .immediate)
        if wasSpeaking { releaseSession() }
    }

    private func releaseSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // Safety argument for `nonisolated(unsafe)` below: the utterance is only used for its object
    // identity (never its mutable properties), and it is retained until the main-actor task has
    // compared it, so its address cannot be reused by a newer utterance in between. The compiler
    // cannot check this; `withExtendedLifetime` keeps it alive but does not synchronise anything.

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        nonisolated(unsafe) let utterance = u
        Task { @MainActor in
            withExtendedLifetime(utterance) {
                let wasSpeaking = self.batch.isSpeaking
                self.batch.finished(ObjectIdentifier(utterance))
                if wasSpeaking && !self.batch.isSpeaking { self.releaseSession() }
            }
        }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        nonisolated(unsafe) let utterance = u
        Task { @MainActor in withExtendedLifetime(utterance) { self.batch.cancelled(ObjectIdentifier(utterance)) } }
    }
}

/// Set once in `init`, read once in `deinit`; never touched concurrently.
private final class ObserverToken: @unchecked Sendable {
    var token: NSObjectProtocol?
}
