import SwiftUI

/// A speech bubble rendered as real text, so it scales with Dynamic Type and is read by VoiceOver.
struct SpeechBubble: View {
    let speaker: String
    let text: String
    var tint: Color = .ink

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
            Text(speaker).font(.caption).bold().foregroundStyle(Color.inkSecondary)
            Text(text).font(.system(.title2, design: .serif, weight: .semibold)).foregroundStyle(tint)
        }
        .padding(Theme.Spacing.regular)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: .rect(cornerRadius: Theme.Radius.card))
        .overlay { RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(tint.opacity(0.3)) }
        .accessibilityElement(children: .combine)
    }
}
