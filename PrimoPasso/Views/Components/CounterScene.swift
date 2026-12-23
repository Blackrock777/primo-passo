import SwiftUI

/// Speakers stay identifiable without relying on colour or the portraits.
struct SpeechBubble: View {
    let person: StoryPerson
    let speaker: String
    let text: String
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.small))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Spacing.medium))
        layout {
            person.portrait.frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                Text(speaker)
                    .font(.subheadline.bold())
                    .foregroundStyle(person.accent)
                Text(text)
                    .font(.system(.title3, design: .serif, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(person.accent.opacity(0.085), in: .rect(cornerRadius: Theme.Radius.control))
        .accessibilityElement(children: .combine)
    }
}
