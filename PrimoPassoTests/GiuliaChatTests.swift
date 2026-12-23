import Foundation
import Testing
@testable import PrimoPasso

private struct TestLanguage: GiuliaLanguage {
    var status: ClassifierAvailability = .available
    var guess: GiuliaPlan? = nil
    var delay: Duration = .zero
    var calls: InFlightCounter? = nil

    func availability() async -> ClassifierAvailability { status }

    func interpret(_ text: String, previous: GiuliaSubject?) async throws -> GiuliaPlan {
        calls?.begin()
        if delay > .zero {
            // Complete even if the caller goes away.
            await Task.detached { try? await Task.sleep(for: delay) }.value
        }
        struct Declined: Error {}
        guard let guess else { throw Declined() }
        return guess
    }
}

@Suite @MainActor
struct GiuliaChatTests {
    private func guide() throws -> ContentRepository {
        try .loadBundled(bundle: Bundle(for: AppModel.self))
    }

    private func waitForAnswer(_ chat: GiuliaChat) async throws {
        for _ in 0..<200 {
            if chat.pending == nil { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        Issue.record("Chat stayed busy")
    }

    @Test func modelHandlesParaphraseAndLocalRulesProtectExplicitPaper() async throws {
        let language = TestLanguage(guess: GiuliaPlan(subject: .housing, request: .findPeople))
        let chat = GiuliaChat(guide: try guide(), language: language, work: InFlightCounter())
        chat.send("Is there a place where I could sleep this term?")
        try await waitForAnswer(chat)
        #expect(chat.turns.last?.method == .model)
        #expect(chat.lastSubject == .housing)
        #expect(chat.turns.last?.reply.message.contains("EDISU") == true)
        chat.send("What is a tax code?")
        try await waitForAnswer(chat)
        #expect(chat.lastSubject == .taxCode)
        #expect(chat.turns.last?.method == .local)
        #expect(chat.turns.last?.reply.sources.first?.id == "ade-tin-foreign")
    }

    @Test func noModelStillSupportsAConversationAndCorrection() async throws {
        let calls = InFlightCounter()
        let chat = GiuliaChat(guide: try guide(), language: TestLanguage(status: .unavailable("off"), calls: calls),
                              work: InFlightCounter())
        for text in ["I lost my postal receipt", "Actually it’s at home", "How do I explain this?"] {
            chat.send(text)
            try await waitForAnswer(chat)
        }
        #expect(chat.turns.map(\.plan.subject) == [.lostReceipt, .receiptAtHome, .receiptAtHome])
        #expect(chat.turns.last?.plan.request == .practice)
        #expect(chat.turns.last?.reply.question?.contains("at home") == true)
        chat.followUp(.findPeople)
        #expect(chat.turns.last?.method == .shortcut)
        #expect(chat.lastSubject == .receiptAtHome)
        #expect(calls.count == 0)
        chat.clear()
        #expect(chat.lastSubject == nil)
        #expect(chat.turns.isEmpty)
    }

    @Test func declinedAndOutOfScopeQuestionsNeverGetInventedAnswers() async throws {
        let chat = GiuliaChat(guide: try guide(), language: TestLanguage(), work: InFlightCounter())
        chat.send("I feel lonely")
        try await waitForAnswer(chat)
        #expect(chat.lastSubject == .community)
        chat.send("What is the capital of Australia?")
        try await waitForAnswer(chat)
        #expect(chat.turns.last?.reply == .noMatch)
        #expect(chat.lastSubject == nil)
        #expect(GiuliaRules("my parent", previous: nil).resolve(nil).subject == .unrelated)
    }

    @Test func noContactOrNumericPasteIsSubmitted() throws {
        let calls = InFlightCounter()
        let chat = GiuliaChat(guide: try guide(), language: TestLanguage(calls: calls), work: InFlightCounter())
        for text in [" ", "123 45", "my.id@example.org", String(repeating: "a", count: 301)] {
            chat.send(text)
            #expect(chat.pending == nil)
        }
        #expect(chat.turns.isEmpty)
        #expect(calls.count == 0)
        #expect(GiuliaChat.inputWarning(String(repeating: "a", count: 300)) == nil)
    }

    @Test func deadlineAndClearingRejectLateResponses() async throws {
        let calls = InFlightCounter()
        let slow = TestLanguage(guess: GiuliaPlan(subject: .housing, request: .explain),
                                delay: .milliseconds(300), calls: calls)
        let work = InFlightCounter()
        let chat = GiuliaChat(guide: try guide(), language: slow, timeout: .milliseconds(65), work: work)
        chat.send("I lost my receipt")
        chat.send("second question")
        try await waitForAnswer(chat)
        #expect(chat.turns.count == 1)
        #expect(chat.lastSubject == .lostReceipt)
        chat.send("Is this a passport?")
        try await waitForAnswer(chat)
        #expect(chat.lastSubject == .passport)
        #expect(calls.count == 1)
        try await Task.sleep(for: .milliseconds(340))
        #expect(chat.lastSubject == .passport)
        chat.send("Where can I sleep?")
        chat.clear()
        try await Task.sleep(for: .milliseconds(100))
        #expect(chat.turns.isEmpty)
        #expect(chat.pending == nil)
    }

    @Test func historyIsBoundedAndFollowUpsDoNotAskAgain() async throws {
        let calls = InFlightCounter()
        let chat = GiuliaChat(guide: try guide(), language: TestLanguage(calls: calls), work: InFlightCounter())
        chat.send("I’m looking for a room")
        try await waitForAnswer(chat)
        for _ in 0..<12 { chat.followUp(.practice) }
        #expect(chat.turns.count == 8)
        #expect(calls.count == 1)
        #expect(chat.turns.allSatisfy { $0.plan.subject == .housing })
    }

    @Test func everyStarterAndContextChangeWorksWithoutAI() {
        let local: [(String, GiuliaSubject?, GiuliaSubject, GiuliaRequest)] = [
            ("I lost my postal receipt", nil, .lostReceipt, .explain),
            ("The slip they handed me after I mailed my application has disappeared.", nil, .lostReceipt, .explain),
            ("I want to meet other students", nil, .community, .explain),
            ("My envelope for the residence application is incomplete", nil, .permitKit, .explain),
            ("I’m paying for medical coverage. What evidence should I carry?", nil, .healthCover, .whatToBring),
            ("What can I tell them?", .community, .community, .practice),
            ("I have to get my fingers scanned", nil, .appointment, .explain),
            ("Should I keep the paper the mail clerk handed me?", nil, .postalReceipt, .explain),
            ("How do I ask for a tax code?", nil, .taxCode, .practice),
            ("Who could help me with that?", .taxCode, .taxCode, .findPeople),
            ("What should I bring?", .permitKit, .permitKit, .whatToBring),
            ("What’s a Questura appointment?", .housing, .appointment, .explain),
            ("What is the capital of Australia?", .taxCode, .unrelated, .explain),
            ("Do they need a photocopy or the real one?", .passport, .passport, .originalOrCopy),
            ("Actually, it’s at home", .lostReceipt, .receiptAtHome, .explain)
        ]
        for (text, prior, subject, request) in local {
            let plan = GiuliaRules(text, previous: prior).resolve(nil)
            #expect(plan == GiuliaPlan(subject: subject, request: request), "\(text) returned \(plan)")
        }
    }

    @Test func everyReplyUsesTheGuideAndRespectsInstitutionScope() throws {
        let guide = try guide()
        for subject in GiuliaSubject.allCases where subject != .unrelated {
            for request in GiuliaRequest.allCases {
                let plan = GiuliaPlan(subject: subject, request: request)
                let reply = GiuliaReply.make(plan, in: guide, profile: .init())
                #expect(!reply.sources.isEmpty)
                #expect(reply.sources.allSatisfy { guide.source($0.id) != nil })
                #expect(reply.question?.last == "?")
                #expect(reply != .noMatch)
            }
        }
        let people = GiuliaPlan(subject: .community, request: .findPeople)
        let unknown = GiuliaReply.make(people, in: guide, profile: .init())
        let enrolled = GiuliaReply.make(people, in: guide, profile: .init(institution: .polito))
        #expect(!unknown.message.contains("PoliTO Buddy"))
        #expect(enrolled.message.contains("PoliTO Buddy"))
    }
}
