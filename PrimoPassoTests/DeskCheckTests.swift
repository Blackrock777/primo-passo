import Foundation
import Testing
@testable import PrimoPasso

@Suite
struct DeskCheckTests {
    @Test(arguments: CounterPaper.allCases, CounterPaper.allCases)
    func compareEveryPair(inBag: CounterPaper, requested: CounterPaper) {
        var check = DeskCheck()
        #expect(check.result == nil)
        check.select(.paper(inBag), for: .student)
        check.selectFormat(.both, for: .student)
        #expect(check.format(for: .student) == nil)
        #expect(check.result == nil)
        check.select(.paper(requested), for: .staff)
        if inBag != requested {
            #expect(check.result == .differentPapers(student: inBag, staff: requested))
            #expect(check.result?.question.contains(inBag.noun) == true)
            #expect(check.result?.question.contains(requested.noun) == true)
            #expect(check.commonPaper == nil)
        } else {
            #expect(check.commonPaper == requested)
            #expect(check.result == nil)
        }
        #expect(check.result?.packingNote == nil)
    }

    @Test(arguments: DeskCheck.Format.allCases, DeskCheck.Format.allCases)
    func versionsAreIndependent(student: DeskCheck.Format, staff: DeskCheck.Format) {
        for paper in CounterPaper.allCases {
            var check = DeskCheck()
            check.select(.paper(paper), for: .staff)
            check.select(.paper(paper), for: .student)
            check.selectFormat(staff, for: .staff)
            #expect(check.result == nil)
            check.selectFormat(student, for: .student)
            if staff == student {
                #expect(check.result == .match(paper, student))
                #expect(check.result?.packingNote == "\(paper.title) · \(student.description)")
            } else {
                #expect(check.result == .differentFormats(paper))
                #expect(check.result?.packingNote == nil)
            }
        }
    }

    @Test(arguments: DeskCheck.Side.allCases)
    func changingPaperForgetsBothFormats(side: DeskCheck.Side) {
        var check = DeskCheck.practice
        check.selectFormat(.both, for: .student)
        #expect(check.result == .match(.passport, .both))
        check.select(.paper(.appointment), for: side)
        #expect(check.format(for: .student) == nil)
        #expect(check.format(for: .staff) == nil)
        #expect(check.result?.packingNote == nil)
        check.select(.paper(.passport), for: side)
        #expect(check.result == nil)
        check.select(.other, for: side)
        #expect(check.result == .other)
        check.select(.other, for: side == .staff ? .student : .staff)
        #expect(check.result == .other)
        #expect(check.result?.packingNote == nil)
        #expect(check.result?.question.contains("write down") == true)
    }

    @Test @MainActor func onlyAnExplicitMatchCanSaveAndReopen() throws {
        let store = InMemoryStateStore()
        let model = AppModel(personalStore: store, scheduler: FakeScheduler(), contentBundle: Bundle(for: AppModel.self))
        #expect(model.updateFacts(SituationFacts(permitApplicationSubmitted: true, documents: ["passport": false])))
        let before = model.personal
        var check = DeskCheck()
        #expect(!model.saveDeskNote(for: check))
        check.select(.other, for: .staff)
        #expect(!model.saveDeskNote(for: check))
        check = .practice
        #expect(!model.saveDeskNote(for: check))
        check.selectFormat(.both, for: .student)
        #expect(try store.load() == before)
        #expect(model.saveDeskNote(for: check))
        #expect(model.saveDeskNote(for: check))
        let item = try #require(model.openDeskNote(for: check))
        #expect(item.detail == "Passport · original and copy")
        #expect(item.kind == .bringDocument)
        #expect(item.documentID == nil)
        #expect(item.prepareBy == nil)
        #expect(item.forAppointmentID == nil)
        var expected = before
        expected.instructions.append(item)
        let reopened = AppModel(personalStore: store, scheduler: FakeScheduler(), contentBundle: Bundle(for: AppModel.self))
        #expect(reopened.personal == expected)
        #expect(reopened.setInstructionResolved(item.id, true))
        #expect(reopened.openDeskNote(for: check) == nil)
        #expect(reopened.saveDeskNote(for: check))
        #expect(reopened.personal.instructions.count == 2)
    }

    @Test @MainActor func saveFailureRollsBackAndCanBeRetried() {
        let store = FailingStore()
        let model = AppModel(personalStore: store, scheduler: FakeScheduler(), contentBundle: Bundle(for: AppModel.self))
        var check = DeskCheck.practice
        check.selectFormat(.original, for: .staff)
        #expect(!model.saveDeskNote(for: check))
        #expect(model.personal.instructions.isEmpty)
        #expect(model.notice != nil)
        store.failSave = false
        #expect(model.saveDeskNote(for: check))
        #expect(store.state.instructions.count == 1)
    }

    @Test @MainActor func practiceNeverWritesToPersonalState() throws {
        let store = InMemoryStateStore()
        let model = AppModel(personalStore: store, scheduler: FakeScheduler(), contentBundle: Bundle(for: AppModel.self))
        model.startStory()
        let session = try #require(model.demo)
        session.go(to: .check)
        #expect(session.practice.result == .differentFormats(.passport))
        session.practice.selectFormat(.both, for: .student)
        #expect(session.practice.result == .match(.passport, .both))
        session.advance()
        #expect(session.chapter == .close)
        session.saveSupportQuestion()
        session.reset()
        #expect(session.practice == .practice)
        #expect(session.state.instructions.isEmpty)
        #expect(store.saveCount == 0)
    }
}
