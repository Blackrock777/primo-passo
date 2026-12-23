import SwiftUI

/// The same offline conversation is available from the cover, Help and the
/// fictional story. Story conversations have no personal save action.
struct GiuliaEntry: View {
    @Environment(AppModel.self) private var model
    @State private var presented = false
    var showOffline = false

    var body: some View {
        Button {
            presented = true
        } label: {
            HStack(spacing: Theme.Spacing.small) {
                StoryPerson.giulia.portrait.frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Ask Giulia")
                        .font(.subheadline.bold()).fixedSize(horizontal: false, vertical: true)
                    if showOffline {
                        Text("Offline chat").font(.caption.weight(.medium)).foregroundStyle(Color.sage)
                    }
                }
                Image(systemName: "bubble.left.fill").font(.caption).accessibilityHidden(true)
            }
            .foregroundStyle(Color.azzurro)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .accessibilityLabel("Ask Giulia")
        .accessibilityHint("Open an offline conversation with a fictional student guide.")
        .sheet(isPresented: $presented) {
            if let guide = model.content {
                GiuliaChatView(guide: guide, profile: model.personal.profile)
            }
        }
    }
}
