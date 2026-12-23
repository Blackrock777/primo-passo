import SwiftUI

struct ArrivalInvitation: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var type
    @Binding var showBoard: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.page) {
            if !type.isAccessibilitySize {
                ViewThatFits(in: .horizontal) {
                    HStack { city; Spacer(); offline }
                    VStack(alignment: .leading) { city; offline }
                }
            }
            VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                PrimoPassoWordmark()
                Text(type.isAccessibilitySize
                     ? "Help Sam and a local student, Giulia, at Turin’s tax office."
                     : "Sam came to Italy to study. A clerk wants a permit. Can you and Giulia, a local student, help Sam reply?")
                    .foregroundStyle(Color.inkSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: model.startStory) {
                HStack(spacing: Theme.Spacing.small) {
                    Text("Try Sam’s story")
                    Spacer(minLength: 0)
                    if !type.isAccessibilitySize {
                        Text("3 min").font(.subheadline)
                        Image(systemName: "arrow.right")
                    }
                }
                .padding(.horizontal, Theme.Spacing.small)
                .frame(minHeight: 44)
            }
            .buttonStyle(PrimaryButtonStyle(tint: .azzurro))
            .accessibilityLabel("Try Sam’s story, 3 minutes")
            .accessibilityHint("Practice with fictional students. Nothing changes in your own journey.")
            actions
            if type.isAccessibilitySize { offline }
        }
        .padding(.horizontal, type.isAccessibilitySize ? Theme.Spacing.regular : Theme.Spacing.large)
        .padding(.vertical, Theme.Spacing.large)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
    }

    private var city: some View {
        Label {
            Text("TURIN, ITALY").tracking(1.6)
        } icon: {
            Image(systemName: "mappin.and.ellipse").foregroundStyle(Color.terracotta)
        }
        .font(.subheadline.bold())
    }

    private var offline: some View {
        Label("Works offline", systemImage: "checkmark.seal.fill")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.sage)
    }

    private var actions: some View {
        let stack = type >= .xLarge
        let layout = stack
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.small))
            : AnyLayout(HStackLayout(spacing: Theme.Spacing.small))
        return layout {
            Button { showBoard = true } label: {
                option("Check together", symbol: "bubble.left.and.bubble.right.fill", color: .terracotta)
            }
            .accessibilityHint("Lay one phone between you to compare documents at a desk.")
            if !stack { Divider().frame(height: 40) }
            Button(action: model.startJourney) {
                option("My journey", symbol: "map.fill", color: .sage)
            }
            .accessibilityHint("Open your private steps, visit notes and questions.")
        }
        .buttonStyle(.plain)
    }

    private func option(_ title: String, symbol: String, color: Color) -> some View {
        let row = type >= .xLarge
        let layout = row
            ? AnyLayout(HStackLayout(spacing: Theme.Spacing.medium))
            : AnyLayout(VStackLayout(spacing: Theme.Spacing.small))
        return layout {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(color)
                .accessibilityHidden(true)
            Text(title).font(.subheadline.bold()).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 48, alignment: row ? .leading : .center)
        .contentShape(.rect)
        .accessibilityLabel(title)
    }
}
