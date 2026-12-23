import SwiftUI

struct BuddyConversation: View {
    let exchange: BuddyExchange
    let wide: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var lineFocused: Bool
    @State private var showLine = false
    @State private var chatting = false
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        if chatting, let guide = model.content {
            GiuliaChatView(guide: guide, profile: StudentProfile()) { chatting = false }
                .presentationDetents([.large])
        } else if wide {
            conversation.presentationSizing(.form)
        } else {
            conversation
                .presentationDetents(type.isAccessibilitySize ? [.large] : [.fraction(0.76), .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var conversation: some View {
        NavigationStack {
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                        if wide, !type.isAccessibilitySize {
                            StoryArt(scene: .campus)
                        }
                        SpeechBubble(person: .sam, speaker: "Sam", text: exchange.question)
                        SpeechBubble(person: .giulia, speaker: "Giulia · Italian classmate", text: exchange.reply)
                        if showLine {
                            VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                                Label("Try saying this", systemImage: "quote.opening")
                                    .font(.headline).foregroundStyle(Color.azzurro)
                                Text(exchange.lineToTry)
                                    .font(.system(.title2, design: .serif, weight: .semibold))
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityFocused($lineFocused)
                            .id("example")
                        } else {
                            Button("Give me a line to try") {
                                withAnimation(reduceMotion ? nil : .snappy) { showLine = true }
                            }
                            .buttonStyle(PrimaryButtonStyle(tint: .azzurro))
                        }
                        Button("Ask your own question", systemImage: "bubble.left.fill") {
                            chatting = true
                        }
                        .font(.subheadline.bold()).frame(minHeight: 44)
                        Text("Practice with fictional students. Confirm requirements with the office.")
                            .font(.footnote).foregroundStyle(Color.inkSecondary)
                            .id("end")
                    }
                    .foregroundStyle(Color.ink)
                    .padding(Theme.Spacing.page)
                }
                .onChange(of: showLine) {
                    if type.isAccessibilitySize { reader.scrollTo("example", anchor: .top) }
                    else { reader.scrollTo("end", anchor: .bottom) }
                    lineFocused = true
                }
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Ask Giulia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .close) { dismiss() }
                        .accessibilityLabel("Back to Sam")
                }
            }
        }
    }
}
