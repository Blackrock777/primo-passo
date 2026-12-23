import SwiftUI

struct ComparisonTicket: View {
    let check: DeskCheck
    var practice = false
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        if let result = check.result {
            let matched = result.packingNote != nil
            let layout = type >= .xxLarge
                ? AnyLayout(VStackLayout(spacing: Theme.Spacing.medium))
                : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Spacing.medium))
            VStack(spacing: Theme.Spacing.small) {
                layout {
                    ForEach(DeskCheck.Side.allCases, id: \.self) { side in
                        VStack(spacing: Theme.Spacing.tight) {
                            if practice {
                                let person: StoryPerson = side == .staff ? .giulia : .sam
                                HStack(spacing: Theme.Spacing.small) {
                                    person.portrait.frame(width: 32, height: 32)
                                    Text(side == .staff ? "Giulia" : "Sam")
                                        .font(.headline).foregroundStyle(person.accent)
                                }
                            } else {
                                Text(side.title).font(.subheadline.bold()).foregroundStyle(Color.inkSecondary)
                            }
                            if case .paper(let paper) = check.selection(for: side) {
                                PaperVersion(paper: paper, format: check.format(for: side) ?? .original)
                                    .frame(width: practice ? 86 : 106, height: practice ? 67 : 83)
                                if !practice { Text(paper.title).font(.headline) }
                                if let format = check.format(for: side) {
                                    Text(format == .both ? "Original + copy" : format.title).font(.subheadline.bold())
                                }
                            } else {
                                Image(systemName: "questionmark.circle.dashed").font(.largeTitle).accessibilityHidden(true)
                                Text(check.selection(for: side) == .other ? "Other" : "No choice yet")
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, Theme.Spacing.medium)
                TicketRule()
                Label(matched ? "Same paper and version" : result.title,
                      systemImage: matched ? "checkmark.circle.fill" : "arrow.left.arrow.right")
                    .font(.headline)
                    .foregroundStyle(matched ? Color.sage : Color.terracotta)
                    .padding(.horizontal, Theme.Spacing.medium)
                Text(result.question)
                    .font(.system(.title3, design: .serif, weight: .semibold))
                    .padding(.horizontal, Theme.Spacing.regular)
            }
            .padding(.vertical, Theme.Spacing.regular)
            .multilineTextAlignment(.center)
            .background(Color.card, in: .rect(cornerRadius: Theme.Radius.card))
            .sensoryFeedback(.success, trigger: matched) { _, now in now }
        }
    }
}
