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
            if model.canWrite { await model.reminders.reconcile(model.personal.appointments) }
        }
    }
}

struct LaunchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.large) {
                Spacer(minLength: 24)
                ArrivalIllustration()
                    .frame(height: 140)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                    Text("Primo Passo")
                        .font(.largeTitle)
                        .bold()
                        .accessibilityAddTraits(.isHeader)
                    Text("Your first steps in Italy")
                        .font(.title3)
                        .foregroundStyle(Color.inkSecondary)
                }
                Text("Rehearse the moment. Leave with your next move.")
                    .font(.title3).bold()
                Text("Explain your situation, prepare for an office visit, and find people who can help. Works offline.")
                    .font(.body)
                if typeSize.isAccessibilitySize {
                    // At the largest sizes the entry points end the page instead of covering it.
                    VStack(spacing: Theme.Spacing.medium) {
                        Button { model.startStory() } label: {
                            Text("Explore the story — about 3 minutes").multilineTextAlignment(.center)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        Button { model.startJourney() } label: { Text("Start my journey").multilineTextAlignment(.center) }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                }
            }
            .foregroundStyle(Color.ink)
            .padding(Theme.Spacing.large)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .safeAreaBar(edge: .bottom) { if !typeSize.isAccessibilitySize { actions } }
        .scrollEdgeEffectStyle(.hard, for: .bottom)
    }

    /// Functional layer: the two entry points float as glass above the page.
    private var actions: some View {
        GlassEffectContainer(spacing: Theme.Spacing.small) {
            VStack(spacing: Theme.Spacing.medium) {
                Button { model.startStory() } label: {
                    Label("Explore the story — about 3 minutes", systemImage: "book")
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(Color.paper)
                }
                .buttonStyle(.glassProminent)
                .tint(.ink)
                Button { model.startJourney() } label: {
                    Label("Start my journey", systemImage: "figure.walk")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.glass)
                .foregroundStyle(Color.ink)
            }
        }
        .font(.headline)
        .controlSize(.large)
        .frame(maxWidth: 640)
        .padding(.horizontal, Theme.Spacing.large)
        .padding(.bottom, Theme.Spacing.small)
        .frame(maxWidth: .infinity)
    }
}

/// Original lightweight illustration drawn in code: a notebook page with a path of steps.
struct ArrivalIllustration: View {
    var body: some View {
        Canvas { ctx, size in
            let page = CGRect(x: size.width / 2 - 90, y: 10, width: 180, height: size.height - 20)
            ctx.fill(Path(roundedRect: page, cornerRadius: 14), with: .color(.card))
            ctx.stroke(Path(roundedRect: page, cornerRadius: 14), with: .color(.ink.opacity(0.25)), lineWidth: 1.5)
            for i in 0..<4 {
                let y = page.minY + 26 + CGFloat(i) * 24
                var line = Path(); line.move(to: CGPoint(x: page.minX + 20, y: y)); line.addLine(to: CGPoint(x: page.maxX - 20, y: y))
                ctx.stroke(line, with: .color(.ink.opacity(0.12)), lineWidth: 1)
            }
            let steps: [CGPoint] = [CGPoint(x: page.minX + 34, y: page.maxY - 22), CGPoint(x: page.midX - 10, y: page.midY + 6),
                                    CGPoint(x: page.maxX - 34, y: page.minY + 30)]
            var path = Path(); path.move(to: steps[0]); path.addLine(to: steps[1]); path.addLine(to: steps[2])
            ctx.stroke(path, with: .color(.terracotta), style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
            for (i, p) in steps.enumerated() {
                let r: CGFloat = i == 2 ? 9 : 6
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                         with: .color(i == 2 ? .sage : .ink))
            }
        }
    }
}
