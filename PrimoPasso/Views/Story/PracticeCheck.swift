import SwiftUI

/// A one-person practice round with the same model and illustrations as the
/// two-person desk. The buddy's request is fictional, never procedural advice.
struct PracticeCheck: View {
    let session: DemoSession

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
            SpeechBubble(person: .giulia, speaker: "Giulia · Playing the clerk", text: "Please bring your passport and a copy.")
            ComparisonTicket(check: session.practice, practice: true)
            Text("What should Sam bring?").font(.headline)
            FormatPicker(side: .student, paper: .passport, selected: session.practice.format(for: .student)) {
                session.practice.selectFormat($0, for: .student)
            }
            if session.practice.result?.packingNote != nil {
                Label("Sam caught the missing copy before leaving.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.sage)
            }
            Text("Practice only. Ask your office what to bring.")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
        }
        .onChange(of: session.practice.result) {
            if let result = session.practice.result {
                AccessibilityNotification.Announcement("\(result.title). \(result.question)").post()
            }
        }
    }
}
