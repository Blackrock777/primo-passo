import SwiftUI

struct MainTabView: View {
    @State private var selection = MainTabView.initialTab

    var body: some View {
        TabView(selection: $selection) {
            Tab("Today", systemImage: "sun.horizon", value: 0) { TodayView() }
            Tab("My Journey", systemImage: "map", value: 1) { JourneyListView() }
            Tab("Help", systemImage: "person.2", value: 2) { HelpView() }
        }
    }

    /// Debug-only `-tab N` launch argument, for screenshots.
    private static var initialTab: Int {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-tab"), i + 1 < args.count, let n = Int(args[i + 1]) { return n }
        #endif
        return 0
    }
}

struct StoreHealthBanner: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if model.remindersWaiting {
            NotebookCard {
                Label("Reminder changes are waiting", systemImage: "bell.badge").font(.headline)
                Text("The system has not answered yet. Your changes are applied in order once it does. If the app is closed first, they are checked again when you reopen it, as long as the system responds. Your appointments here are up to date.")
                    .font(.subheadline)
            }
        }
        if model.remindersNeedRetry {
            NotebookCard {
                Label("Some reminders are not set", systemImage: "bell.slash").font(.headline)
                Text("They were chosen but not scheduled, for example because the app closed first. Your appointments are saved, and their reminders show in the app.")
                    .font(.subheadline)
                Button("Set them now") { Task { await model.retryReminders() } }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(!model.canWrite)
            }
        }
        if model.storeHealth != .ok {
            NotebookCard {
                Label("Your saved journey is protected", systemImage: "lock.shield").font(.headline).foregroundStyle(Color.terracotta)
                Text(model.lockedMessage).font(.subheadline)
                Button("Start fresh (keep the old file aside)") { model.startFreshKeepingOldFile() }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
    }
}

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var editingProfile = false
    @State private var recordingVisit = false
    @State private var addingAppointment = false
    @State private var showingCard = TodayView.debugShowsCard

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                    StoreHealthBanner()
                    if let engine = model.engine {
                        let plan = engine.plan(state: model.personal, clock: model.clock)
                        // Hero: the one thing to do next, visually distinct from everything below.
                        VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                            Text("Your next step".uppercased())
                                .font(.caption).bold().tracking(0.8)
                                .foregroundStyle(Color.sage)
                            NextActionSummary(plan: plan, showsParallel: false)
                            actionLink(plan.primary)
                                .buttonStyle(PrimaryButtonStyle(tint: .sage))
                            if case .task(let id) = plan.primary.kind {
                                NavigationLink { TaskSupportView(taskID: id) } label: {
                                    Label("Who can help with this", systemImage: "person.2")
                                        .frame(minHeight: 44, alignment: .leading)
                                }
                                .font(.subheadline).bold()
                                Text("Booking or emailing an office needs the internet. The preparation steps work offline.")
                                    .font(.footnote).foregroundStyle(Color.inkSecondary)
                            }
                            if !plan.parallel.isEmpty {
                                Text("At the same time").font(.subheadline).bold().foregroundStyle(Color.sage)
                                ForEach(plan.parallel, id: \.title) { a in
                                    if case .task(let id) = a.kind, let task = model.content?.task(id) {
                                        NavigationLink { TaskDetailView(task: task) } label: {
                                            Label(a.title, systemImage: "arrow.triangle.branch")
                                                .frame(minHeight: 44, alignment: .leading)
                                        }
                                        .font(.subheadline)
                                    }
                                }
                            }
                        }
                        .padding(Theme.Spacing.page)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.sage.opacity(0.12), in: .rect(cornerRadius: Theme.Radius.card))
                        .overlay {
                            RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Color.sage.opacity(0.35), lineWidth: 1.5)
                        }
                        .accessibilityElement(children: .contain)
                        if case .scope(let reason) = plan.primary.kind,
                           let msg = model.content?.pack.scopeMessages.first(where: { $0.reason == reason }) {
                            NotebookCard {
                                Text("What you can do").font(.headline)
                                ForEach(msg.suggestions, id: \.self) { Label($0, systemImage: "arrow.right") }
                            }
                        }
                    }
                    NotebookCard {
                        Text("Before your visit").font(.headline)
                        if hasCard {
                            // The fastest path at a counter: one tap to the staff-facing card.
                            Button { showingCard = true } label: {
                                Label("Show my card", systemImage: "rectangle.expand.vertical")
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            NavigationLink { MyCardView() } label: {
                                Label("Edit my situation card", systemImage: "text.bubble").frame(minHeight: 44, alignment: .leading)
                            }
                        } else {
                            NavigationLink { MyCardView() } label: {
                                Label("Prepare my situation card", systemImage: "text.bubble").frame(minHeight: 44, alignment: .leading)
                            }
                            Text("Confirm what is true, and the card writes the sentences for you.")
                                .font(.subheadline).foregroundStyle(Color.inkSecondary)
                        }
                        CounterBoardButton()
                        NavigationLink { PersonalRehearsalView() } label: {
                            Label("Rehearse the counter moment", systemImage: "theatermasks").frame(minHeight: 44, alignment: .leading)
                        }
                    }
                    .font(.body).bold()
                    .fullScreenCover(isPresented: $showingCard) {
                        if let pack = model.content?.pack {
                            LargeCardView(card: PhraseCardBuilder.build(facts: model.personal.facts, library: pack.phrases))
                        }
                    }
                    appointments
                    NotebookCard {
                        Text("After your visit").font(.headline)
                        Button { recordingVisit = true } label: {
                            Label("After my visit: what did they ask?", systemImage: "square.and.pencil")
                                .frame(minHeight: 44, alignment: .leading)
                        }
                        .font(.body).bold()
                        .disabled(!model.canWrite)
                        if !model.personal.instructions.isEmpty {
                            let open = model.personal.instructions.filter { !$0.resolved }.count
                            NavigationLink { InstructionsView() } label: {
                                Label(open > 0 ? "What staff asked you to do (\(open) to do)" : "What staff asked you to do",
                                      systemImage: "list.bullet.clipboard")
                                    .frame(minHeight: 44, alignment: .leading)
                            }
                        }
                    }
                    Button { editingProfile = true } label: {
                        Label(model.personal.profile == StudentProfile() ? "Tell us your situation" : "Review my answers",
                              systemImage: "person.text.rectangle")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    Text("Your answers stay on this device.").font(.footnote).foregroundStyle(Color.inkSecondary)
                }
                .foregroundStyle(Color.ink)
                .padding(Theme.Spacing.page)
                .frame(maxWidth: Theme.readableWidth).frame(maxWidth: .infinity)
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Home", systemImage: "house") { model.returnToLaunch() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { SettingsView() } label: { Label("More", systemImage: "ellipsis.circle") }
                }
            }
            .sheet(isPresented: $editingProfile) { ProfileFormView() }
            .sheet(isPresented: $recordingVisit) { AfterVisitView() }
            .sheet(isPresented: $addingAppointment) { AppointmentEditor(existing: nil) }
        }
    }

    @ViewBuilder private func actionLink(_ action: NextAction) -> some View {
        switch action.kind {
        case .task(let id):
            if let task = model.content?.task(id) {
                NavigationLink("Open: \(task.shortTitle)") { TaskDetailView(task: task) }.font(.headline)
            }
        case .getHelp(let id):
            NavigationLink("See who can help") { TaskSupportView(taskID: id) }.font(.headline)
        case .appointment(let id):
            NavigationLink("Open appointment") { AppointmentDetailView(appointmentID: id) }.font(.headline)
        case .instruction(let id):
            NavigationLink("Open this step") { InstructionDetailView(instructionID: id) }.font(.headline)
        case .completeProfile:
            Button("Answer a few questions") { editingProfile = true }.font(.headline)
        case .scope, .allClear:
            EmptyView()
        }
    }

    private static var debugShowsCard: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-showCard")
        #else
        false
        #endif
    }

    /// Whether the card says anything the student confirmed. An empty card is never shown to staff.
    private var hasCard: Bool {
        guard let pack = model.content?.pack else { return false }
        return PhraseCardBuilder.build(facts: model.personal.facts, library: pack.phrases).assertionCount > 0
    }

    private var appointments: some View {
        let upcoming = model.personal.appointments
            .filter { ($0.date ?? .distantPast) > model.clock.now.addingTimeInterval(-24 * 3600) }
            .sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
        return NotebookCard {
            Text("Appointments").font(.headline)
            if upcoming.isEmpty {
                Label("No appointments yet", systemImage: "calendar").font(.subheadline).bold()
                Text("Record one from your official confirmation. This app does not book appointments.")
                    .font(.subheadline).foregroundStyle(Color.inkSecondary)
            }
            ForEach(upcoming) { a in
                NavigationLink { AppointmentDetailView(appointmentID: a.id) } label: {
                    VStack(alignment: .leading) {
                        Text(a.title).font(.body).bold()
                        if let d = a.date { Text("\(RomeTime.format(d)) · Italy time").font(.subheadline) }
                    }
                }
            }
            let pastCount = model.personal.appointments.count - upcoming.count
            if pastCount > 0 {
                NavigationLink { PastAppointmentsView() } label: {
                    Label("Past appointments (\(pastCount))", systemImage: "clock.arrow.circlepath")
                        .frame(minHeight: 44)
                }
            }
            Button { addingAppointment = true } label: { Label("Record an appointment", systemImage: "calendar.badge.plus") }
                .disabled(!model.canWrite)
        }
    }
}

/// Appointments more than a day old, newest first, so a visit can still be opened, edited,
/// deleted or followed up ("What did they ask you to do next?").
struct PastAppointmentsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let past = model.personal.appointments
            .filter { ($0.date ?? .distantPast) <= model.clock.now.addingTimeInterval(-24 * 3600) }
            .sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
        List(past) { a in
            NavigationLink { AppointmentDetailView(appointmentID: a.id) } label: {
                VStack(alignment: .leading) {
                    Text(a.title).font(.body).bold()
                    if let d = a.date { Text("\(RomeTime.format(d)) · Italy time").font(.subheadline) }
                }
            }
        }
        .overlay { if past.isEmpty { ContentUnavailableView("No past appointments", systemImage: "calendar") } }
        .scrollContentBackground(.hidden)
        .background(Color.paper.ignoresSafeArea())
        .navigationTitle("Past appointments")
    }
}

// MARK: - Personal card & rehearsal

struct MyCardView: View {
    @Environment(AppModel.self) private var model
    @State private var draft = SituationFacts()
    @State private var presenting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                if let pack = model.content?.pack {
                    Text("Confirm only what is true. Changes save as you make them, and you can correct them at any time.")
                        .foregroundStyle(Color.inkSecondary)
                    FactsEditor(facts: $draft, library: pack.phrases)
                    let card = PhraseCardBuilder.build(facts: model.personal.facts, library: pack.phrases)
                    SituationCardView(card: card)
                    Button { presenting = true } label: { Label("Show my card", systemImage: "rectangle.expand.vertical") }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(card.assertionCount == 0)
                        .fullScreenCover(isPresented: $presenting) { LargeCardView(card: card) }
                    if card.assertionCount == 0 {
                        Text("Confirm at least one fact above first. An empty card is not shown to staff.")
                            .font(.footnote).foregroundStyle(Color.inkSecondary)
                    }
                }
            }
            .foregroundStyle(Color.ink)
            .padding(Theme.Spacing.page)
            .frame(maxWidth: Theme.readableWidth).frame(maxWidth: .infinity)
        }
        .background(Color.paper.ignoresSafeArea())
        .navigationTitle("My situation card")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { draft = model.personal.facts }
        .onChange(of: draft) { _, new in
            guard new != model.personal.facts else { return }   // appearing or reverting is not an edit
            // If the save fails, show the saved facts again so the screen never claims an unsaved answer.
            // Either way, show what was saved: a contradiction may have been resolved, or the save failed.
            _ = model.updateFacts(new)
            draft = model.personal.facts
        }
    }
}

struct PersonalRehearsalView: View {
    @Environment(AppModel.self) private var model
    @State private var state: RehearsalState?
    @State private var applied = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                if let pack = model.content?.pack, let s = state {
                    Text(pack.rehearsal.setting + " Choose what is true for you. There is no score.")
                        .foregroundStyle(Color.inkSecondary)
                    Label(pack.rehearsal.disclaimer, systemImage: "theatermasks")
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                    RehearsalView(pack: pack, state: s, factsApplied: applied,
                                  choose: { id in
                                      if let n = RehearsalEngine.choose(id, state: s, scene: pack.rehearsal) { state = n; applied = false }
                                  },
                                  back: { state = RehearsalEngine.back(s); applied = false },
                                  restart: { state = RehearsalEngine.start(pack.rehearsal); applied = false },
                                  applyFacts: {
                                      var f = model.personal.facts
                                      f.apply(s.proposed)
                                      applied = model.updateFacts(f)
                                  })
                    if model.route == .outOfScope(.existingItalianPermit) || s.proposed.permitIssued == true {
                        Text("If you already hold an Italian permit, the first-application checklist does not apply to you. Update \"Your situation\" on Today so the app shows the right guidance.")
                            .font(.footnote).foregroundStyle(Color.inkSecondary)
                    }
                }
            }
            .foregroundStyle(Color.ink)
            .padding(Theme.Spacing.page)
            .frame(maxWidth: Theme.readableWidth).frame(maxWidth: .infinity)
        }
        .background(Color.paper.ignoresSafeArea())
        .navigationTitle("Rehearse")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if state == nil, let pack = model.content?.pack { state = RehearsalEngine.start(pack.rehearsal) } }
    }
}
