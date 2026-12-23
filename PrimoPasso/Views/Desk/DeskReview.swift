import SwiftUI

/// The only part of the board that can access personal data.
struct DeskReview: View {
    @Environment(AppModel.self) private var model
    let check: DeskCheck?
    @Binding var single: CounterExchange
    let back: () -> Void
    let restart: () -> Void
    @State private var failure: String?
    @AccessibilityFocusState private var focused: Bool

    private var question: String? {
        guard let first = check?.result?.question else { return single.question }
        if let request = single.request { return "\(first) \(request.question)" }
        return first
    }

    var body: some View {
        Text("Before you leave")
            .font(.system(.title, design: .serif, weight: .bold))
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($focused)
            .onAppear { focused = true }
        if let check {
            ComparisonTicket(check: check)
            if let note = check.result?.packingNote {
                let saved = model.openDeskNote(for: check) != nil
                Text(saved ? "In Today, open your visit notes to edit this or link it to an appointment."
                           : "Save only if staff asked you to bring this. Matching taps don’t confirm an office requirement.")
                    .foregroundStyle(Color.inkSecondary)
                Button {
                    handleSave(model.saveDeskNote(for: check))
                } label: {
                    Label(saved ? "Saved in Today" : "Save what to bring", systemImage: saved ? "checkmark" : "bag.badge.plus")
                }
                .accessibilityHint(note)
                .buttonStyle(PrimaryButtonStyle(tint: .sage))
                .disabled(saved || !model.canWrite)
            } else {
                Text("Ask for the details in writing. You can save the question while you’re unsure.")
                    .foregroundStyle(Color.inkSecondary)
            }
        }
        if let question {
            let saved = model.personal.savedQuestions.contains { $0.text == question }
            if check == nil {
                Text(question).font(.title2.bold()).foregroundStyle(Color.sage)
            }
            DisclosureGroup("Add a follow-up") {
                ForEach(CounterExchange.Request.allCases) { choice in
                    if choice != .format || check?.commonPaper == nil {
                        let active = single.request == choice
                        Button {
                            single.request = active ? nil : choice
                        } label: {
                            Label(choice.title, systemImage: active ? "checkmark.circle.fill" : "circle")
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                }
            }
            .frame(minHeight: 44)
            if check != nil, let request = single.request {
                Text(request.question).font(.headline)
            }
            Button {
                handleSave(model.saveQuestion(question, resourceID: SavedQuestion.ownQuestion))
            } label: {
                Label(saved ? "Saved in Help" : "Save question in Help", systemImage: saved ? "bookmark.fill" : "bookmark")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(saved || !model.canWrite)
            .onChange(of: question) { failure = nil }
        }
        if let failure {
            Text(failure).foregroundStyle(Color.terracotta)
        }
        if !model.canWrite { Text(model.lockedMessage).font(.footnote) }
        Button("Back to the board", systemImage: "arrow.uturn.backward", action: back)
            .frame(minHeight: 44)
        Button("Start a new check", systemImage: "arrow.counterclockwise", action: restart)
            .frame(minHeight: 44)
    }

    private func handleSave(_ success: Bool) {
        if success {
            failure = nil
        } else {
            // Present the error here while the full-screen board covers the root alert.
            failure = model.notice?.message ?? "Couldn’t save. Try again before closing."
            model.notice = nil
            if let failure { AccessibilityNotification.Announcement(failure).post() }
        }
    }
}
