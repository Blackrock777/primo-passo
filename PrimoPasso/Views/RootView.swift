import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if let error = model.loadError {
                ContentUnavailableView("Guide content could not load", systemImage: "exclamationmark.triangle",
                                       description: Text("The bundled guide is damaged. Please reinstall the app.\n\(error)"))
            } else {
                switch model.mode {
                case .launch: LaunchView()
                case .story:
                    if let demo = model.demo { StoryView(session: demo) }
                case .journey: MainTabView()
                }
            }
        }
        .background(Color.paper.ignoresSafeArea())
        .alert(model.notice?.title ?? "", isPresented: Binding(get: { model.notice != nil }, set: { if !$0 { model.notice = nil } })) {
            Button("OK") { model.notice = nil }
        } message: {
            Text(model.notice?.message ?? "")
        }
        .task {
            // Remove orphaned or duplicate pending reminders left from a previous run.
            await model.reconcileReminders()
        }
    }
}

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
                TurinPostcard()
                    .frame(maxWidth: vertical == .compact ? 285 : 520)
                    .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                    Text("Primo Passo")
                        .font(.system(.largeTitle, design: .serif, weight: .black))
                        .accessibilityAddTraits(.isHeader)
                    Text("Your first visit to an Italian office")
                        .font(.title3.bold())
                    Text("You ask for a tax code. They ask for a permit. All you have is a receipt. What do you say?")
                        .font(.body)
                        .foregroundStyle(Color.inkSecondary)
                }
                VStack(spacing: Theme.Spacing.small) {
                    Button { model.startStory() } label: {
                        Label("Try Sam’s story · 3 min", systemImage: "ticket")
                            .multilineTextAlignment(.center)
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: .sage))
                    Button { model.startJourney() } label: {
                        Label("My journey", systemImage: "figure.walk")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                Divider()
                VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                    Text("Already at the counter?")
                        .font(.subheadline).foregroundStyle(Color.inkSecondary)
                    CounterBoardButton()
                }
            }
            .foregroundStyle(Color.ink)
            .padding(type.isAccessibilitySize ? Theme.Spacing.regular : Theme.Spacing.large)
            .frame(maxWidth: 568, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color.paper.ignoresSafeArea())
    }

    private var location: some View {
        Label("TURIN, ITALY", systemImage: "tram.fill")
            .font(.caption.bold()).tracking(1.5)
            .foregroundStyle(Color.terracotta)
    }

    private var offline: some View {
        Label("Works offline", systemImage: "checkmark.seal")
            .font(.caption.bold()).foregroundStyle(Color.sage)
    }
}
