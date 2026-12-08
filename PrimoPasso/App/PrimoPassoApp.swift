import SwiftUI

@main
struct PrimoPassoApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(.ink)
        }
    }
}

@MainActor @Observable
final class AppModel {
    enum Mode { case launch, story, journey }

    let content: ContentRepository?
    let loadError: String?
    let clock: AppClock = SystemClock()
    let personalStore: StateStore
    var personal = JourneyState()
    var mode: Mode = .launch
    var demo: DemoSession?

    init(personalStore: StateStore = FileStateStore.personalDefault()) {
        self.personalStore = personalStore
        do {
            let repo = try ContentRepository.loadBundled()
            content = repo; loadError = nil
        } catch {
            content = nil; loadError = String(describing: error)
        }
        personal = (try? personalStore.load()) ?? JourneyState()
        #if DEBUG
        // Screenshot helper: `-demoChapter N` opens the story at chapter N (0–5) with sample answers.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-demoChapter"), i + 1 < args.count, let n = Int(args[i + 1]),
           let chapter = DemoSession.Chapter(rawValue: n) {
            startStory()
            demo?.facts = PhraseFacts(newlyArrived: true, firstTaxCode: true, permitNotIssued: true,
                                      documentIDs: ["passport", "visa"])
            demo?.setChecklist("tc-passport", have: true)
            demo?.setChecklist("tc-form", have: false)
            if n >= 3 { demo?.saveSampleAppointment() }
            if n >= 4 { demo?.saveQuestion("How did you request your first tax code?", resourceID: "pisa") }
            if n >= 2 { demo?.permitPreparationRevealed = true }
            demo?.go(to: chapter)
        }
        #endif
    }

    var engine: JourneyEngine? { content.map { JourneyEngine(content: $0.pack) } }

    func startStory() {
        guard let content else { return }
        // A fresh, isolated in-memory session every time.
        demo = DemoSession(content: content.pack, clock: clock)
        mode = .story
    }

    /// The only way personal state changes: mutate, then save atomically.
    func updatePersonal(_ change: (inout JourneyState) -> Void) {
        change(&personal)
        try? personalStore.save(personal)
    }

    func deletePersonalData() {
        try? personalStore.deleteAll()
        personal = JourneyState()
    }

    func startJourney() { mode = .journey }
    func returnToLaunch() { mode = .launch; demo = nil }
}
