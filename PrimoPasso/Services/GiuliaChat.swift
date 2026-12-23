import Foundation
import Observation

/// One sheet, one in-memory conversation. No AppModel, disk, reminders or profile
/// are available to the model. The only history passed to it is a subject enum.
@MainActor @Observable
final class GiuliaChat {
    enum Method: Equatable, Sendable {
        case model, local, shortcut
    }

    struct Turn: Identifiable {
        let id = UUID()
        let text: String
        let plan: GiuliaPlan
        let reply: GiuliaReply
        let method: Method
    }

    static let characterLimit = 300
    private static let modelWork = InFlightCounter()
    private let guide: ContentRepository
    private let profile: StudentProfile
    private let language: any GiuliaLanguage
    private let timeout: Duration
    private let work: InFlightCounter
    private(set) var turns: [Turn] = []
    private(set) var pending: String?
    private(set) var status: ClassifierAvailability?
    private var requestID = UUID()
    private var running: Task<Void, Never>?

    init(guide: ContentRepository, profile: StudentProfile = StudentProfile(),
         language: any GiuliaLanguage = AppleGiuliaLanguage(), timeout: Duration = .seconds(8),
         work: InFlightCounter? = nil) {
        self.guide = guide
        self.profile = profile
        self.language = language
        self.timeout = timeout
        self.work = work ?? Self.modelWork
    }

    var lastSubject: GiuliaSubject? {
        guard let subject = turns.last?.plan.subject, subject != .unrelated else { return nil }
        return subject
    }

    func refresh() async {
        let available = await language.availability()
        if !Task.isCancelled { status = available }
    }

    static func inputWarning(_ text: String) -> String? {
        if text.count > characterLimit { return "Use 300 characters or fewer." }
        if text.contains("@") || text.lazy.filter(\.isNumber).prefix(5).count == 5 {
            return "Please remove email addresses and personal numbers before asking."
        }
        return nil
    }

    func send(_ input: String) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard pending == nil, !text.isEmpty, Self.inputWarning(input) == nil else { return }
        let id = UUID()
        requestID = id
        pending = text
        let previous = lastSubject
        running = Task { [weak self, language, work, timeout] in
            let result = try? await Deadline.run(timeout) {
                guard work.tryBegin() else { return nil as GiuliaPlan? }
                defer { work.end() }
                try Task.checkCancellation()
                guard await language.availability() == .available else { return nil }
                try Task.checkCancellation()
                return try await language.interpret(text, previous: previous)
            }
            guard let self, !Task.isCancelled, id == requestID else { return }
            let plan = GiuliaRules(text, previous: previous).resolve(result)
            let usedModel = result != nil && result?.subject != .unrelated && result?.subject == plan.subject
            append(text, plan: plan, method: usedModel ? .model : .local)
        }
    }

    /// The student explicitly chose the follow-up, so no inference is needed.
    func followUp(_ request: GiuliaRequest) {
        guard pending == nil, let subject = lastSubject else { return }
        append(request.label, plan: GiuliaPlan(subject: subject, request: request), method: .shortcut)
    }

    func cancel() {
        requestID = UUID()
        running?.cancel()
        running = nil
        pending = nil
    }

    func clear() {
        cancel()
        turns.removeAll()
    }

    private func append(_ text: String, plan: GiuliaPlan, method: Method) {
        let reply = GiuliaReply.make(plan, in: guide, profile: profile)
        if turns.count == 8 { turns.removeFirst() }
        turns.append(Turn(text: text, plan: plan, reply: reply, method: method))
        pending = nil
        running = nil
    }
}

extension GiuliaRequest {
    var label: String {
        switch self {
        case .practice: "What can I say?"
        case .findPeople: "Who can help?"
        case .whatToBring: "What should I bring?"
        case .originalOrCopy: "Original or copy?"
        case .whenAndWhere: "When and where?"
        case .explain: "What does it mean?"
        }
    }
}
