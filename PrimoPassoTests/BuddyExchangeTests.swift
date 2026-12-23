import Foundation
import Testing
@testable import PrimoPasso

@Suite @MainActor
struct BuddyExchangeTests {
    private func session() throws -> DemoSession {
        let pack = try ContentRepository.loadBundled(bundle: Bundle(for: AppModel.self)).pack
        return DemoSession(content: pack)
    }

    @Test func suggestionsFollowThePaperAndReset() throws {
        let story = try session()
        let arrival = story.buddyExchange
        let replies = CounterPaper.storyPapers.map { paper in
            story.inspectedPaper = paper
            return story.buddyExchange.reply
        }
        #expect(Set(replies).count == 3)
        story.inspectedPaper = .receipt
        #expect(story.buddyExchange.lineToTry.contains("postal receipt"))
        #expect(story.permitAnswer == nil)
        story.reset()
        #expect(story.buddyExchange == arrival)
    }

    @Test(arguments: DemoSession.PermitAnswer.allCases)
    func onlyOfferAReceiptWhenPresent(answer: DemoSession.PermitAnswer) throws {
        let story = try session()
        story.advance()
        story.answerPermit(answer)
        let before = story.phraseCard.sentences.map(\.text)
        let example = story.buddyExchange.lineToTry
        #expect(example.contains("see my postal receipt") == (answer == .appliedWithReceipt))
        #expect(example.contains("at home") == (answer == .receiptAway))
        #expect(story.phraseCard.sentences.map(\.text) == before)
        #expect(story.permitAnswer == answer)
    }

    @Test func practiceReflectsBothDirectionsOfAChange() throws {
        let story = try session()
        story.chapter = .check
        let different = story.buddyExchange
        story.practice.selectFormat(.both, for: .student)
        #expect(story.buddyExchange != different)
        story.practice.selectFormat(.copy, for: .student)
        #expect(story.buddyExchange == different)
        #expect(story.practice.format(for: .student) == .copy)
    }
}
