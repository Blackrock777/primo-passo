import SwiftUI

struct AskGiulia: View {
    let session: DemoSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var width
    @State private var presented = false
    @Namespace private var portrait

    var body: some View {
        Button {
            presented = true
        } label: {
            HStack(spacing: Theme.Spacing.small) {
                StoryPerson.giulia.portrait
                    .frame(width: 32, height: 32)
                    .matchedTransitionSource(id: "giulia", in: portrait)
                Text("Ask Giulia").font(.subheadline.bold()).foregroundStyle(Color.ink)
            }
        }
        .accessibilityLabel("Ask Giulia")
        .accessibilityHint("Read a suggestion from Sam’s Italian classmate for this part of the story.")
        .sheet(isPresented: $presented) {
            let conversation = BuddyConversation(exchange: session.buddyExchange, wide: width == .regular)
            if reduceMotion {
                conversation
            } else {
                conversation.navigationTransition(.zoom(sourceID: "giulia", in: portrait))
            }
        }
    }
}
