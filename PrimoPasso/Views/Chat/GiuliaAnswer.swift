import SwiftUI

struct GiuliaQuestion: View {
    let text: String
    var body: some View {
        Text(verbatim: text)
            .foregroundStyle(Color.paper)
            .padding(.horizontal, Theme.Spacing.regular)
            .padding(.vertical, Theme.Spacing.medium)
            .background(Color.azzurro, in: .rect(cornerRadius: Theme.Radius.card))
            .padding(.leading, Theme.Spacing.large)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityLabel("You said \(text)")
            .privacySensitive()
    }
}

struct GiuliaAnswer: View {
    let turn: GiuliaChat.Turn
    let practice: Bool
    @Environment(AppModel.self) private var model

    var body: some View {
        let reply = turn.reply
        VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
            HStack(spacing: Theme.Spacing.small) {
                StoryPerson.giulia.portrait.frame(width: 40, height: 40)
                VStack(alignment: .leading) {
                    Text("Giulia").font(.headline).foregroundStyle(Color.terracotta)
                    Text(turn.method == .model ? "On-device AI · Guide text" : "Offline guide")
                        .font(.caption).foregroundStyle(Color.inkSecondary)
                }
            }
            Text(reply.title)
                .font(.system(.title2, design: .serif, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Text(reply.message).fixedSize(horizontal: false, vertical: true)
            if let question = reply.question {
                VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                    Label("Try saying this", systemImage: "quote.opening")
                        .foregroundStyle(Color.azzurro).font(.subheadline.bold())
                    Text(question)
                        .font(.system(.title3, design: .serif, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                    if !practice {
                        let saved = model.personal.savedQuestions.contains { $0.text == question }
                        Button(saved ? "Saved in Help" : "Save line in Help",
                               systemImage: saved ? "bookmark.fill" : "bookmark") {
                            model.saveQuestion(question, resourceID: SavedQuestion.ownQuestion)
                        }
                        .font(.subheadline.bold())
                        .frame(minHeight: 44)
                        .disabled(saved || !model.canWrite)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Spacing.regular)
                .background(Color.azzurro.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.control))
            }
            if !reply.sources.isEmpty {
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                        Text("Background for this topic. Confirm current requirements with the office.")
                        ForEach(reply.sources) { source in SourceRow(source: source) }
                    }
                    .font(.footnote).padding(.bottom, Theme.Spacing.small)
                } label: {
                    Label("Guide sources", systemImage: "book.closed")
                        .font(.subheadline.bold()).frame(minHeight: 44)
                }
            }
        }
        .padding(Theme.Spacing.regular)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: .rect(cornerRadius: Theme.Radius.card))
    }
}
