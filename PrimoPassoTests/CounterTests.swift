import Foundation
import Testing
@testable import PrimoPasso

@Suite @MainActor
struct CounterTests {
    private let pack: ContentPack

    init() throws {
        pack = try ContentRepository.loadBundled(bundle: Bundle(for: AppModel.self)).pack
    }

    @Test(arguments: CounterPaper.allCases)
    func exploringAnyPictureLeavesSamAndTheStudentAlone(paper: CounterPaper) throws {
        let store = InMemoryStateStore()
        let model = AppModel(personalStore: store, scheduler: FakeScheduler(), contentBundle: Bundle(for: AppModel.self))
        let personal = model.personal
        model.startStory()
        let session = try #require(model.demo)
        let sample = session.state
        session.inspectedPaper = paper
        #expect(session.state == sample)
        #expect(pack.term(paper.id)?.plain.isEmpty == false)
        session.advance()
        #expect(session.taxCodeAnswer == .firstRequest)
        #expect(session.permitAnswer == .appliedWithReceipt)
        session.answerPermit(.receiptAway)
        session.saveSupportQuestion()
        session.reset()
        #expect(session.inspectedPaper == nil)
        #expect(session.permitAnswer == nil)
        #expect(session.savedQuestions.isEmpty)
        model.startJourney()
        #expect(model.personal == personal)
        #expect(try store.load() == personal)
    }

    @Test(arguments: DemoSession.PermitAnswer.allCases)
    func returningFromTheFirstScreenPreservesEdits(answer: DemoSession.PermitAnswer) {
        let session = DemoSession(content: pack)
        session.advance()
        session.answerTaxCode(.notSure)
        session.answerPermit(answer)
        session.back()
        session.advance()
        #expect(session.taxCodeAnswer == .notSure)
        #expect(session.permitAnswer == answer)
    }

    @Test func leavingTheReceiptAtHomeOnlyRemovesPossession() throws {
        let session = DemoSession(content: pack)
        session.advance()
        let withReceipt = session.permitAnswerText
        session.choose("submitted")
        session.choose("submitted-continue")
        #expect(session.honestChoices.contains { $0.id == "receipt-yes" })
        session.answerPermit(.receiptAway)
        #expect(session.rehearsal.nodeID == "start")
        #expect(session.facts.permitApplicationSubmitted == true)
        #expect(session.facts.permitIssued == false)
        #expect(session.facts.documents["permit-receipt"] == false)
        #expect(session.lastChange.removed.count == 1)
        #expect(session.lastChange.added.isEmpty)
        #expect(!session.permitAnswerText.contains("receipt"))
        #expect(session.branch == .receiptAway)
        #expect(try #require(session.move).supportQuestion.contains("at home"))
        session.choose("submitted")
        session.choose("submitted-continue")
        session.choose("receipt-yes")
        #expect(session.rehearsal.nodeID == "receipt-ask")
        session.choose("receipt-no")
        #expect(session.rehearsal.nodeID == "missing")
        session.answerPermit(.appliedWithReceipt)
        #expect(session.permitAnswerText == withReceipt)
        #expect(session.branch == .submitted)
        session.answerPermit(.notSure)
        #expect(session.facts.documents["permit-receipt"] == nil)
        #expect(session.branch == .unsure)
    }

    @Test func theBoardOnlySavesTheReviewedQuestion() throws {
        let store = InMemoryStateStore()
        let model = AppModel(personalStore: store, scheduler: FakeScheduler(), contentBundle: Bundle(for: AppModel.self))
        var expected = model.personal
        var exchange = CounterExchange()
        #expect(exchange.question == nil)
        exchange.select(.paper(.permit))
        exchange.request = .time
        exchange.select(.paper(.receipt))
        #expect(exchange.request == nil)
        #expect(exchange.paper == .receipt)
        exchange.request = .format
        let question = try #require(exchange.question)
        #expect(question == "Do you mean the receipt from the post office? Do I need the original, a copy, or both?")
        #expect(try store.load() == expected)
        for _ in 0..<2 { #expect(model.saveQuestion(question, resourceID: SavedQuestion.ownQuestion)) }
        let saved = try #require(model.personal.savedQuestions.first)
        #expect(saved.text == question)
        expected.savedQuestions = [saved]
        #expect(try store.load() == expected)
        exchange.select(.other)
        #expect(exchange.paper == nil)
        #expect(exchange.request == nil)
        #expect(exchange.question?.contains("write down") == true)
        exchange.select(nil)
        #expect(exchange.question == nil)
    }

    @Test func everyFollowUpIsAQuestionAcrossBothSides() throws {
        var exchange = CounterExchange()
        for paper in CounterPaper.allCases {
            exchange.select(.paper(paper))
            for request in CounterExchange.Request.allCases {
                exchange.request = request
                let question = try #require(exchange.question)
                #expect(question == paper.question + " " + request.question)
                #expect(question.filter { $0 == "?" }.count == 2)
            }
        }
    }

    @Test func buddyContactComesFromTheUniversityAndRespectsScope() throws {
        let repo = ContentRepository(pack: pack)
        let community = try #require(pack.helpTopics.first { $0.id == "community" })
        let buddy = try #require(repo.resource("polito-buddy"))
        #expect(community.resourceIDs.contains(buddy.id))
        #expect(pack.task("community")?.resourceIDs.contains(buddy.id) == true)
        #expect(buddy.contacts.first?.value == "buddy@polito.it")
        #expect(pack.source("polito-buddy")?.url.host() == "www.polito.it")
        #expect(!repo.resources(community.resourceIDs, for: StudentProfile()).contains(buddy))
        #expect(repo.resources(community.resourceIDs, for: StudentProfile(institution: .polito)).contains(buddy))
    }

    @Test func rehearsalRejectsAnOptionalLoopEvenWithAnExit() throws {
        let scene = pack.rehearsal
        let start = try #require(scene.node(scene.startNodeID))
        let loop = RehearsalChoice(id: "loop", label: "Again", next: start.id, patch: nil, requires: nil)
        let bad = RehearsalNode(id: start.id, speaker: start.speaker, text: start.text, note: nil,
                                glossaryIDs: [], isEnd: false, choices: start.choices + [loop], claims: nil)
        let cyclic = RehearsalScene(disclaimer: scene.disclaimer, setting: scene.setting, startNodeID: start.id,
                                    nodes: [bad] + scene.nodes.filter { $0.id != start.id })
        #expect(RehearsalEngine.problems(in: scene).isEmpty)
        #expect(RehearsalEngine.problems(in: cyclic) == ["rehearsal cycle at \(start.id)"])
    }
}
