import SwiftUI

struct CloseChapter: View {
    let session: DemoSession

    var body: some View {
        let story = session.content.story
        VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
            StoryArt(scene: .walk)
            SpeechBubble(person: .sam, speaker: "Sam at the tax office", text: session.permitAnswerText)
            if let move = session.move {
                VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                    Label(move.action, systemImage: "arrow.right.circle.fill")
                        .font(.headline).foregroundStyle(Color.sage)
                        .padding(.horizontal, Theme.Spacing.regular)
                    TicketRule()
                    VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                        Text("Ask the university desk").font(.subheadline.bold()).foregroundStyle(Color.inkSecondary)
                        Text("“\(move.supportQuestion)”").font(.system(.title3, design: .serif, weight: .semibold))
                        Button(action: session.saveSupportQuestion) {
                            Label(session.supportQuestionSaved ? "Saved for practice" : "Save for Sam",
                                  systemImage: session.supportQuestionSaved ? "bookmark.fill" : "bookmark")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(session.supportQuestionSaved)
                        if session.supportQuestionSaved {
                            Text("This question stays in the story. Your journey is unchanged.").font(.footnote)
                        }
                    }
                    .padding(.horizontal, Theme.Spacing.regular)
                }
                .padding(.vertical, Theme.Spacing.regular)
                .background(Color.card, in: .rect(cornerRadius: Theme.Radius.card))
                DisclosureGroup("Why this step?") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                        ForEach(session.permitAnswerSentences) { sentence in
                            Label(sentence.because, systemImage: "info.circle")
                        }
                        Text(move.suggestion)
                        Text(move.sourcedNote)
                        ForEach(move.sourceIDs.compactMap(session.content.source)) { source in
                            SourceRow(source: source)
                        }
                    }
                    .padding(.top, Theme.Spacing.small)
                }
                .frame(minHeight: 44)
            }
            SpeechBubble(person: .giulia, speaker: "Giulia", text: "Want to try it together? Open Check together from home and lay your phone between us. We’ll each tap what we heard.")
            DisclosureGroup("Why I built this") {
                VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                    ForEach(story.creatorClosingParagraphs, id: \.self) { Text($0) }
                    Text(story.supportPeopleNote)
                }
                .padding(.top, Theme.Spacing.small)
            }
            .frame(minHeight: 44)
            Text(story.bookendNote).font(.footnote).foregroundStyle(Color.inkSecondary)
            Button("Replay the story", systemImage: "arrow.counterclockwise", action: session.reset)
                .frame(minHeight: 44)
        }
    }
}
