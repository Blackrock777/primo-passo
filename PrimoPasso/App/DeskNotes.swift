import Foundation

extension AppModel {
    /// An open packing note can be reused across visits. A resolved note is
    /// history and cannot suppress a later request for the same document.
    func openDeskNote(for check: DeskCheck) -> StaffInstruction? {
        guard let note = check.result?.packingNote else { return nil }
        return personal.instructions.first {
            !$0.resolved && $0.kind == .bringDocument && $0.documentID == nil && $0.detail == note
        }
    }

    /// The student explicitly confirmed what to bring. Never set possession,
    /// infer eligibility, schedule a date or advance a task from a board tap.
    @discardableResult
    func saveDeskNote(for check: DeskCheck) -> Bool {
        guard let note = check.result?.packingNote else { return false }
        if openDeskNote(for: check) != nil { return true }
        return addInstruction(.bringDocument, detail: note) != nil
    }
}
