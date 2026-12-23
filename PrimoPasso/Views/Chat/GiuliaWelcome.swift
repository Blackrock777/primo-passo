import SwiftUI

struct GiuliaWelcome: View {
    let status: ClassifierAvailability?
    let practice: Bool
    let ask: (String) -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
            if !type.isAccessibilitySize {
                StoryArt(scene: .skyline)
            }
            HStack(spacing: Theme.Spacing.medium) {
                StoryPerson.giulia.portrait.frame(width: 56, height: 56)
                VStack(alignment: .leading) {
                    Text("Hi, I’m Giulia.").font(.system(.title, design: .serif, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                    Text("Fictional student guide · Turin").font(.subheadline).foregroundStyle(Color.terracotta)
                }
            }
            Text("Tell me what’s on your mind. We can look it up together and practise what to say.")
            GiuliaStarters(ask: ask)
            DisclosureGroup {
                VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                    if case .unavailable(let reason) = status {
                        Text("\(reason). Local matching and the same guide are available.")
                    }
                    Text("When available, Apple Intelligence interprets your question and the last topic on this device. Replies use wording and sources from the app. Check requirements with the office.")
                    Text(practice ? "This practice chat can’t save anything." : "Only a line you choose to save goes to Help.")
                }
                .padding(.top, Theme.Spacing.small)
                .font(.footnote)
            } label: {
                Label(status == .available ? "Apple Intelligence · On device" : "Offline guide",
                      systemImage: "iphone")
                    .font(.subheadline.bold()).frame(minHeight: 44)
            }
            Text("Leave out names, codes and document numbers.")
                .font(.footnote).foregroundStyle(Color.inkSecondary)
        }
    }
}

struct GiuliaStarters: View {
    let ask: (String) -> Void
    var body: some View {
        VStack(spacing: Theme.Spacing.small) {
            ForEach(["I lost my postal receipt", "I want to meet other students", "How do I ask for a tax code?"], id: \.self) { example in
                Button { ask(example) } label: {
                    HStack {
                        Text(example)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right").accessibilityHidden(true)
                    }
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.azzurro)
                    .padding(.horizontal, Theme.Spacing.medium)
                    .padding(.vertical, Theme.Spacing.small)
                    .frame(minHeight: 46)
                    .background(Color.azzurro.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.control))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(example)
            }
        }
    }
}
