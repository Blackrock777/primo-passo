import SwiftUI

struct GiuliaChatView: View {
    @State private var chat: GiuliaChat
    @State private var draft = ""
    @FocusState private var writing: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let backToStory: (() -> Void)?
    private var practice: Bool { backToStory != nil }

    init(guide: ContentRepository, profile: StudentProfile, backToStory: (() -> Void)? = nil) {
        self.backToStory = backToStory
        _chat = State(initialValue: GiuliaChat(guide: guide, profile: profile))
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                        if chat.turns.isEmpty && chat.pending == nil {
                            GiuliaWelcome(status: chat.status, practice: practice) { ask($0) }
                        }
                        ForEach(chat.turns) { turn in
                            GiuliaQuestion(text: turn.text)
                            GiuliaAnswer(turn: turn, practice: practice)
                                .id(turn.id)
                        }
                        if let pending = chat.pending {
                            GiuliaQuestion(text: pending)
                            HStack {
                                ProgressView()
                                Text("Checking on this device…").font(.subheadline)
                                Spacer()
                                Button("Stop", action: chat.cancel).frame(minHeight: 44)
                            }
                        } else if let last = chat.turns.last {
                            GiuliaFollowUps(plan: last.plan, followUp: chat.followUp, ask: ask)
                        }
                        Color.clear.frame(height: 1).id("end")
                    }
                    .padding(Theme.Spacing.page)
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(Color.ink)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: chat.pending) {
                    if chat.pending != nil { reader.scrollTo("end", anchor: .bottom) }
                }
                .onChange(of: chat.turns.last?.id) {
                    guard let turn = chat.turns.last else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                        if type.isAccessibilitySize {
                            reader.scrollTo(turn.id, anchor: .top)
                        } else {
                            reader.scrollTo("end", anchor: .bottom)
                        }
                    }
                    AccessibilityNotification.Announcement("Giulia. \(turn.reply.title). \(turn.reply.message)").post()
                }
            }
            .background(Color.paper.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) { composer }
            .navigationTitle("Ask Giulia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) {
                        if let backToStory { backToStory() } else { dismiss() }
                    }.accessibilityLabel("Close chat")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Clear chat", systemImage: "trash") {
                        draft = ""
                        chat.clear()
                    }
                    .disabled(chat.turns.isEmpty && chat.pending == nil && draft.isEmpty)
                }
            }
        }
        .presentationDragIndicator(.visible)
        .task { await chat.refresh() }
        .onDisappear { chat.clear() }
    }

    private var composer: some View {
        let warning = GiuliaChat.inputWarning(draft)
        let ready = !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && chat.pending == nil && warning == nil
        return VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            if let warning {
                Text(warning).font(.footnote.bold()).foregroundStyle(Color.terracotta)
            }
            HStack(alignment: .bottom, spacing: Theme.Spacing.small) {
                TextField(type.isAccessibilitySize ? "Ask…" : "Ask a question…", text: $draft, axis: .vertical)
                    .lineLimit(1...(type.isAccessibilitySize ? 2 : 4))
                    .focused($writing)
                    .privacySensitive()
                    .accessibilityIdentifier("GiuliaComposer")
                    .autocorrectionDisabled()
                    .padding(.horizontal, Theme.Spacing.regular)
                    .padding(.vertical, Theme.Spacing.medium)
                    .frame(minHeight: 48)
                    .background(Color.card, in: .rect(cornerRadius: Theme.Radius.card))
                    .contentShape(.rect)
                    .onTapGesture { writing = true }
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.Radius.card)
                            .strokeBorder(Color.ink.opacity(0.18))
                            .allowsHitTesting(false)
                    }
                    .accessibilityLabel("Question for Giulia")
                Button {
                    ask(draft)
                    draft = ""
                } label: {
                    Image(systemName: "arrow.up")
                        .resizable().scaledToFit().frame(width: 20, height: 20).bold()
                        .frame(width: 48, height: 48)
                        .foregroundStyle(Color.paper)
                        .background(ready ? Color.azzurro : Color.inkSecondary, in: .circle)
                }
                .disabled(!ready)
                .accessibilityLabel("Send question")
            }
            if !type.isAccessibilitySize && !writing {
                Label("Offline · Chat clears when you close it", systemImage: "lock.fill")
                    .font(.caption)
                    .foregroundStyle(Color.inkSecondary)
            }
        }
        .frame(maxWidth: 560)
        .padding(.horizontal, Theme.Spacing.page)
        .padding(.vertical, Theme.Spacing.small)
        .frame(maxWidth: .infinity)
        .background(Color.paper)
        .overlay(alignment: .top) { Divider() }
    }

    private func ask(_ text: String) {
        writing = false
        chat.send(text)
    }
}
