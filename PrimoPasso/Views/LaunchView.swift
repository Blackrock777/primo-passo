import SwiftUI

struct LaunchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.verticalSizeClass) private var vertical
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.page) {
                ViewThatFits(in: .horizontal) {
                    HStack { location; Spacer(); offline }
                    VStack(alignment: .leading, spacing: Theme.Spacing.small) { location; offline }
                }
                VStack(spacing: 0) {
                    TurinPostcard()
                        .frame(maxWidth: vertical == .compact ? 280 : .infinity)
                    VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                        Text("Primo Passo")
                            .font(.system(.largeTitle, design: .serif, weight: .black).scaled(by: 1.18))
                            .accessibilityAddTraits(.isHeader)
                        Text("New student in Italy? The tax office asks for a permit. You have a receipt. What do you say?")
                            .font(.body)
                            .foregroundStyle(Color.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Theme.Spacing.regular)
                    TicketRule()
                    Button(action: model.startStory) {
                        HStack(spacing: Theme.Spacing.small) {
                            if type.isAccessibilitySize {
                                Text("Try Sam’s story · 3 min")
                            } else {
                                Image(systemName: "tram.fill").accessibilityHidden(true)
                                Text("Try Sam’s story")
                                Spacer(minLength: 0)
                                Text("3 min").font(.subheadline)
                                Image(systemName: "arrow.right").accessibilityHidden(true)
                            }
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: .sage))
                    .accessibilityLabel("Try Sam’s story, 3 minutes")
                    .padding(Theme.Spacing.regular)
                }
                .background(Color.card, in: .rect(cornerRadius: Theme.Radius.card))
                .shadow(color: Color.ink.opacity(0.06), radius: 8, y: 3)
                CounterBoardButton()
                Button(action: model.startJourney) {
                    Label("My journey", systemImage: "figure.walk")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(.rect)
                }
            }
            .foregroundStyle(Color.ink)
            .padding(type.isAccessibilitySize ? Theme.Spacing.regular : Theme.Spacing.page)
            .frame(maxWidth: 536, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.paper.ignoresSafeArea())
    }

    private var location: some View {
        HStack(spacing: Theme.Spacing.small) {
            HStack(spacing: 0) {
                Color.sage
                Color.white
                Color.terracotta
            }
            .frame(width: 27, height: 18)
            .clipShape(.rect(cornerRadius: 3))
            .accessibilityHidden(true)
            Text("TURIN, ITALY")
                .font(.caption.bold()).tracking(1.5)
        }
    }

    private var offline: some View {
        Label("Works offline", systemImage: "checkmark.seal")
            .font(.subheadline.bold()).foregroundStyle(Color.sage)
    }
}
