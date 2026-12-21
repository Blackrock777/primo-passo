import SwiftUI

/// Lay one device between two people. A tap at either edge changes the
/// same local selection. This view has no access to the student's records.
struct AcrossTheDesk: View {
    @Binding var exchange: CounterExchange
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            DeskSide(exchange: $exchange, staff: true)
                .rotationEffect(.degrees(180))
                .background(Color.sage.opacity(0.08))
            Divider()
            DeskSide(exchange: $exchange, staff: false)
            Divider()
            Button(exchange.question == nil ? "Close facing view" : "Use this question") {
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle(tint: .sage))
            .frame(maxWidth: 520)
            .padding(.horizontal, Theme.Spacing.regular)
            .padding(.vertical, Theme.Spacing.small)
        }
        .background(Color.paper.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .onChange(of: exchange.selection) {
            if let question = exchange.question { AccessibilityNotification.Announcement(question).post() }
        }
    }
}

private struct DeskSide: View {
    @Binding var exchange: CounterExchange
    let staff: Bool

    var body: some View {
        ViewThatFits(in: .vertical) {
            controls.fixedSize(horizontal: false, vertical: true)
            ScrollView { controls }
        }
        .frame(maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(staff ? "Facing staff" : "Facing student")
    }

    private var controls: some View {
        VStack(spacing: Theme.Spacing.small) {
            Text(staff ? "Which document do you mean?" : "Place the phone between you")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(exchange.question ?? (staff ? "Tap a picture to show the student." : "Either person can tap. Both sides change."))
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.sage)
            PaperPicker(selected: exchange.paper, feedback: !staff) { exchange.select(.paper($0)) }
            Button {
                exchange.select(.other)
            } label: {
                Label("Something else", systemImage: exchange.selection == .other ? "checkmark.circle.fill" : "pencil")
                    .frame(minHeight: 44)
            }
            .font(.subheadline.bold())
            .accessibilityAddTraits(exchange.selection == .other ? .isSelected : [])
        }
        .padding(Theme.Spacing.medium)
        .frame(maxWidth: 540)
        .frame(maxWidth: .infinity)
    }
}

/// A rehearsal is disposable, even when opened from the story's last page.
struct PracticeDeskButton: View {
    @State private var exchange = CounterExchange()
    @State private var presented = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            Button {
                exchange.select(nil)
                presented = true
            } label: {
                Label("Try face to face", systemImage: "person.2")
            }
            .buttonStyle(SecondaryButtonStyle())
            .fullScreenCover(isPresented: $presented) {
                AcrossTheDesk(exchange: $exchange)
            }
            if let question = exchange.question {
                Text(question).font(.headline).foregroundStyle(Color.sage)
            } else {
                Text("Lay the phone between two people. Tap a paper from either side.")
                    .font(.footnote).foregroundStyle(Color.inkSecondary)
            }
        }
    }
}
