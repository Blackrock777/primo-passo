import SwiftUI

struct MainTabView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TabView {
            Tab("Today", systemImage: "sun.horizon") { TodayView() }
            Tab("My Journey", systemImage: "map") { JourneyListView() }
            Tab("Help", systemImage: "person.2") { HelpView() }
        }
    }
}

// MARK: - Today

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var editingProfile = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let engine = model.engine {
                        let plan = engine.plan(profile: model.personal.profile, progress: model.personal.progress,
                                               appointments: model.personal.appointments, clock: model.clock)
                        NotebookCard {
                            Text("Your next step").font(.headline).foregroundStyle(Color.sage)
                            NextActionSummary(plan: plan)
                            if case .task(let id) = plan.primary.kind, let task = model.content?.task(id) {
                                NavigationLink("Open: \(task.shortTitle)") { TaskDetailView(task: task) }
                                    .font(.headline)
                            }
                        }
                        if case .scope(let reason) = plan.primary.kind,
                           let msg = model.content?.pack.scopeMessages.first(where: { $0.reason == reason }) {
                            NotebookCard {
                                Text("What you can do").font(.headline)
                                ForEach(msg.suggestions, id: \.self) { Label($0, systemImage: "arrow.right") }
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
                .padding(20)
                .frame(maxWidth: 720).frame(maxWidth: .infinity)
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Home", systemImage: "house") { model.returnToLaunch() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { SecondaryMenuView() } label: { Image(systemName: "ellipsis.circle").accessibilityLabel("More") }
                }
            }
            .sheet(isPresented: $editingProfile) { ProfileFormView() }
        }
    }
}

// MARK: - Profile (personal onboarding)

struct ProfileFormView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var profile = StudentProfile()
    @State private var knowsArrival = false
    @State private var arrival = Date()

    var body: some View {
        NavigationStack {
            Form {
                Section("Where") {
                    optionalPicker("City", $profile.city, [(.turin, "Turin"), (.other, "Another city")])
                    optionalPicker("Institution", $profile.institution,
                                   [(.polito, "Politecnico di Torino"), (.otherTurinInstitution, "Another institution in Turin"), (.unknown, "Not sure")])
                }
                Section {
                    optionalPicker("Situation", $profile.situation, [
                        (.nonEUStudyVisaD, "First arrival on a type D study visa (non-EU)"),
                        (.euEEASwiss, "EU, EEA or Swiss citizen"),
                        (.existingItalianPermit, "I already have an Italian permit"),
                        (.mobilityFromEUCountry, "I have a permit from another EU country"),
                        (.otherOrUnsure, "Something else / not sure")])
                    optionalPicker("Length of stay", $profile.stayLength,
                                   [(.moreThan90Days, "More than 90 days"), (.upTo90Days, "90 days or less"), (.unsure, "Not sure")])
                } header: { Text("Situation") } footer: {
                    Text("We ask about your situation, not your nationality. Skip anything you are unsure about.")
                }
                Section("Arrival") {
                    Toggle("I know my arrival date", isOn: $knowsArrival)
                    if knowsArrival {
                        DatePicker("Arrival in Italy", selection: $arrival, displayedComponents: .date)
                            .environment(\.timeZone, RomeTime.timeZone)
                    }
                }
                Section("Progress so far") {
                    optionalPicker("Official tax code already assigned", $profile.hasOfficialTaxCode, [(true, "Yes"), (false, "No")])
                    optionalPicker("Permit application", $profile.permitStage, [
                        (.notStarted, "Not started"), (.preparingKit, "Preparing the kit"),
                        (.submitted, "Submitted at the post office"), (.fingerprintingAttended, "Fingerprinting attended"),
                        (.unsure, "Not sure")])
                    optionalPicker("Health cover", $profile.healthCover, [
                        (.none, "Not arranged"), (.preparing, "Arranging it"), (.haveEvidence, "I have evidence"), (.unsure, "Not sure")])
                    optionalPicker("Accommodation", $profile.accommodation, [
                        (.secured, "Secured"), (.temporary, "Temporary"), (.searching, "Still searching")])
                }
            }
            .navigationTitle("Your situation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        profile.arrivalDay = knowsArrival ? RomeTime.calendarDay(for: arrival) : nil
                        model.updatePersonal { $0.profile = profile }
                        dismiss()
                    }
                }
            }
            .onAppear {
                profile = model.personal.profile
                if let d = profile.arrivalDay, let date = RomeTime.date(day: d, hour: 12, minute: 0) {
                    knowsArrival = true; arrival = date
                }
            }
        }
    }

    private func optionalPicker<T: Hashable>(_ title: String, _ binding: Binding<T?>, _ options: [(T, String)]) -> some View {
        Picker(title, selection: binding) {
            Text("Skip").tag(T?.none)
            ForEach(options, id: \.0) { Text($0.1).tag(T?.some($0.0)) }
        }
    }
}

// MARK: - My Journey

struct JourneyListView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            List {
                if let content = model.content, let engine = model.engine {
                    let profile = model.personal.profile
                    if case .outOfScope = JourneyEngine.route(for: profile) {
                        Section {
                            Text("These steps are written for a first-time non-EU student in Turin. They may not apply to you — use them as background only.")
                                .font(.footnote)
                        }
                    }
                    Section {
                        ForEach(JourneyEngine.pilotOrder.compactMap(content.task)) { task in
                            NavigationLink { TaskDetailView(task: task) } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Label(task.shortTitle, systemImage: task.symbol).font(.headline)
                                    HStack {
                                        StatusBadge(status: engine.effectiveStatus(of: task.id, profile: profile, progress: model.personal.progress))
                                        if engine.isBlocked(task, profile: profile, progress: model.personal.progress) {
                                            Label("After an earlier step", systemImage: "lock").font(.caption)
                                                .foregroundStyle(Color.inkSecondary)
                                        }
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    } footer: {
                        Text("All guidance stays readable even when a step is waiting on another one.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("My Journey")
        }
    }
}

struct TaskDetailView: View {
    @Environment(AppModel.self) private var model
    let task: JourneyTask

    private var isPoliTO: Bool { model.personal.profile.isPoliTO }
    private var progress: TaskProgress { model.personal.progress[task.id] ?? TaskProgress() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(task.title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                Text(task.summary).foregroundStyle(Color.inkSecondary)
                statusPicker
                section("Why this matters", "lightbulb") { Text(task.whyItMatters) }
                let items = task.whatToBring.filter { isPoliTO || !$0.isPoliToOnly }
                if !items.isEmpty {
                    section("What to bring", "bag") {
                        ForEach(items) { item in
                            ChecklistRow(item: item, state: progress.checklist[item.id]) { have in
                                model.updatePersonal { $0.progress[task.id, default: TaskProgress()].checklist[item.id] = have }
                            }
                            if progress.checklist[item.id] == false {
                                Label(item.ifMissing, systemImage: "arrow.turn.down.right").font(.subheadline).foregroundStyle(Color.terracotta)
                            }
                        }
                        if JourneyEngine.isChecklistReady(task, progress: progress, isPoliTO: isPoliTO) {
                            Label("Checklist ready. This is your preparation — not an official result.", systemImage: "checkmark.seal")
                                .font(.subheadline).foregroundStyle(Color.sage)
                        }
                    }
                }
                section("What to do", "list.number") {
                    ForEach(Array(task.whatToDo.filter { isPoliTO || !$0.isPoliToOnly }.enumerated()), id: \.offset) { i, step in
                        Text("\(i + 1). \(step.text)")
                    }
                }
                if let say = task.whatToSay { section("What to say", "text.bubble") { Text(say) } }
                section("What happens next", "arrow.forward") { Text(task.whatHappensNext) }
                if let cost = task.costNote { section("Costs", "eurosign") { Text(cost) } }
                section("Source and review date", "doc.text.magnifyingglass") {
                    ForEach(model.content?.sources(task.sourceIDs) ?? []) { SourceRow(source: $0) }
                }
            }
            .foregroundStyle(Color.ink)
            .padding(20)
            .frame(maxWidth: 720).frame(maxWidth: .infinity)
        }
        .background(Color.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private var statusPicker: some View {
        let allowed: [TaskStatus] = task.kind == .officialProcedure
            ? [.notStarted, .preparing, .submitted, .waiting, .needsHelp, .completed, .notApplicable]
            : [.notStarted, .preparing, .needsHelp, .completed, .notApplicable]
        return Picker("My status", selection: Binding(
            get: { progress.status },
            set: { s in model.updatePersonal { $0.progress[task.id, default: TaskProgress()].status = s } })) {
            ForEach(allowed, id: \.self) { Label($0.label, systemImage: $0.symbol).tag($0) }
        }
        .pickerStyle(.menu)
    }

    private func section<C: View>(_ title: String, _ symbol: String, @ViewBuilder _ c: () -> C) -> some View {
        NotebookCard {
            Label(title, systemImage: symbol).font(.headline).foregroundStyle(Color.sage).accessibilityAddTraits(.isHeader)
            c()
        }
    }
}

struct SourceRow: View {
    let source: SourceRecord
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(source.title).font(.subheadline.weight(.semibold))
            Text("\(source.issuer) · \(source.scope)").font(.caption)
            Text("Reviewed \(source.researchDate) · \(source.editorialStatus == .reviewed ? "Reviewed" : "Needs review")")
                .font(.caption).foregroundStyle(Color.inkSecondary)
            Text(source.url.absoluteString).font(.caption2).foregroundStyle(Color.inkSecondary).textSelection(.enabled)
            if let n = source.note { Text(n).font(.caption).foregroundStyle(Color.inkSecondary) }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Help

struct HelpView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""

    private var topics: [HelpTopic] {
        let all = model.content?.pack.helpTopics ?? []
        let q = query.lowercased().trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return all }
        return all.filter { t in
            t.title.lowercased().contains(q) || t.keywords.contains { q.contains($0) || $0.contains(q) }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Help topics") {
                    if topics.isEmpty {
                        Text("No exact match. Browse the topics below or ask the university desk.")
                    }
                    ForEach(topics.isEmpty ? (model.content?.pack.helpTopics ?? []) : topics) { topic in
                        NavigationLink { HelpTopicView(topic: topic) } label: {
                            VStack(alignment: .leading) {
                                Text(topic.title).font(.headline)
                                Text(topic.summary).font(.subheadline).foregroundStyle(Color.inkSecondary)
                            }
                        }
                    }
                }
                Section("People and places") {
                    ForEach(model.content?.resources(for: model.personal.profile.institution == nil ? nil : model.personal.profile) ?? []) { r in
                        ResourceCard(resource: r, sources: model.content?.sources(r.sourceIDs) ?? [])
                            .listRowBackground(Color.clear)
                    }
                }
            }
            .searchable(text: $query, prompt: "Search help, e.g. \"tax code\"")
            .scrollContentBackground(.hidden)
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Help")
        }
    }
}

struct HelpTopicView: View {
    @Environment(AppModel.self) private var model
    let topic: HelpTopic
    var body: some View {
        List {
            Section { Text(topic.summary) }
            Section("Steps") {
                ForEach(topic.taskIDs.compactMap { model.content?.task($0) }) { t in
                    NavigationLink(t.shortTitle) { TaskDetailView(task: t) }
                }
            }
            Section("Who can help") {
                ForEach(topic.resourceIDs.compactMap { model.content?.resource($0) }) { r in
                    ResourceCard(resource: r, sources: model.content?.sources(r.sourceIDs) ?? []).listRowBackground(Color.clear)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.paper.ignoresSafeArea())
        .navigationTitle(topic.title)
    }
}

// MARK: - Secondary: Sources, Settings, Why I built this

struct SecondaryMenuView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmDelete = false

    var body: some View {
        List {
            Section("Sources") {
                ForEach(model.content?.pack.sources ?? []) { SourceRow(source: $0) }
            }
            Section("Why I built this") {
                ForEach(model.content?.pack.story.momentParagraphs ?? [], id: \.self) { Text($0) }
            }
            Section {
                Button("Delete my local data", role: .destructive) { confirmDelete = true }
            } header: { Text("Settings") } footer: {
                Text("Content researched \(model.content?.pack.researchDate ?? "—"). Offline does not mean always current — check the sources before acting.")
            }
        }
        .navigationTitle("More")
        .confirmationDialog("Delete all your answers and progress on this device?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { model.deletePersonalData() }
        }
    }
}
