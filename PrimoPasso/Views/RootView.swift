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
            #if DEBUG
            // A temporary journey has no authority over the device's reminders.
            if model.personalStore is InMemoryStateStore { return }
            #endif
            // Remove orphaned or duplicate pending reminders left from a previous run.
            await model.reconcileReminders()
        }
    }
}
