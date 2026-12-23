import SwiftUI

struct CounterBoardButton: View {
    @State private var presented = false
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        Button {
            presented = true
        } label: {
            HStack(spacing: Theme.Spacing.medium) {
                if !type.isAccessibilitySize {
                    PaperVersion(paper: .receipt, format: .both)
                        .frame(width: 64, height: 55)
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                    Text("Check together").font(.headline)
                    Text("One phone, two sides of the desk.")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").font(.headline).foregroundStyle(Color.sage)
            }
            .multilineTextAlignment(.leading)
            .padding(Theme.Spacing.regular)
            .background(Color.card, in: .rect(cornerRadius: Theme.Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Color.ink.opacity(0.13))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Check together")
        .accessibilityHint("Compare documents across the desk or point to a picture on one side. No personal details are shown.")
        .fullScreenCover(isPresented: $presented) { CounterBoard() }
    }
}
