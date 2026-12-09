import SwiftUI

struct HelpView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var noteDraft = ""
    @State private var worry = ""
    @State private var router = WorryRouter(classifier: OnDeviceWorryClassifier())

    private var allTopics: [HelpTopic] { model.content?.pack.helpTopics ?? [] }

    private var matches: [HelpTopic] {
        let q = query.lowercased().trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return allTopics }
        return allTopics.filter { t in
            t.title.lowercased().contains(q) || t.keywords.contains { q.contains($0) || $0.contains(q) }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                WorrySection(worry: $worry, router: router, topics: allTopics)
                Section("Help topics") {
                    if matches.isEmpty {
                        Text("No exact match. Browse all topics below, or ask the university desk.")
                    }
                    ForEach(matches.isEmpty ? allTopics : matches) { topic in
                        NavigationLink { HelpTopicView(topic: topic) } label: {
                            VStack(alignment: .leading) {
                                Text(topic.title).font(.headline)
                                Text(topic.summary).font(.subheadline).foregroundStyle(Color.inkSecondary)
                            }
                        }
                    }
                }
                Section {
                    if model.personal.savedQuestions.isEmpty {
                        Text("Save a question from any support card, or write one here.").foregroundStyle(Color.inkSecondary)
                    }
                    ForEach(model.personal.savedQuestions) { q in
                        Label(q.text, systemImage: "bookmark")
                    }
                    .onDelete { idx in idx.map { model.personal.savedQuestions[$0].id }.forEach { model.deleteQuestion($0) } }
                    HStack {
                        TextField("Write a question", text: $noteDraft, axis: .vertical)
                        Button("Save") { if model.saveQuestion(noteDraft, resourceID: SavedQuestion.ownQuestion) { noteDraft = "" } }
                            .disabled(noteDraft.trimmingCharacters(in: .whitespaces).isEmpty || !model.canWrite)
                    }
                } header: { Text("My questions and notes") } footer: { Text("Stored only on this device.") }
                Section("People and places") {
                    ForEach(model.content?.resources(for: model.personal.profile) ?? []) { r in
                        ResourceCard(resource: r, sources: model.content?.sources(r.sourceIDs) ?? []) { q in
                            model.saveQuestion(q, resourceID: r.id)
                        }
                        .listRowBackground(Color.clear)
                    }
                    if (model.content?.hiddenPoliToResourceCount(for: model.personal.profile) ?? 0) > 0 {
                        Text("Some services are only for PoliTO students. They appear when your institution is set to PoliTO.")
                            .font(.footnote).foregroundStyle(Color.inkSecondary)
                    }
                }
            }
            .searchable(text: $query, prompt: "Search help, e.g. \"tax code\"")
            .scrollContentBackground(.hidden)
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Help")
        }
        // Leaving the Help tab cancels a lookup in progress. (Not on the section: List rows disappear on scroll.)
        .onDisappear { router.cancel() }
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
                // Same applicability rule as the main directory.
                ForEach(model.content?.resources(topic.resourceIDs, for: model.personal.profile) ?? []) { r in
                    ResourceCard(resource: r, sources: model.content?.sources(r.sourceIDs) ?? []) { q in
                        model.saveQuestion(q, resourceID: r.id)
                    }
                    .listRowBackground(Color.clear)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.paper.ignoresSafeArea())
        .navigationTitle(topic.title)
    }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("oneStepAtATime") private var oneStep = false
    @State private var confirmDelete = false

    var body: some View {
        List {
            Section {
                Toggle("One step at a time", isOn: $oneStep)
            } header: { Text("Reading") } footer: {
                Text("Shows task guidance one section at a time. The content is the same.")
            }
            Section("Sources") {
                ForEach(model.content?.pack.sources ?? []) { SourceRow(source: $0) }
            }
            Section("Why I built this") {
                ForEach(model.content?.pack.story.creatorParagraphs ?? [], id: \.self) { Text($0) }
            }
            Section {
                Button("Delete my local data", role: .destructive) { confirmDelete = true }
            } header: { Text("Your data") } footer: {
                Text("Content researched \(model.content?.pack.researchDate ?? "—"). Offline does not mean always current — check the sources before acting.")
            }
        }
        .navigationTitle("More")
        .confirmationDialog("Delete all your answers, progress, appointments, notes and recovery copies on this device?",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { Task { await model.deletePersonalData() } }
        }
    }
}

/// "What's worrying you?" — free text routed to ONE authored topic. Never shows generated text.
struct WorrySection: View {
    @Binding var worry: String
    let router: WorryRouter
    let topics: [HelpTopic]

    var body: some View {
        Section {
            TextField("e.g. The office asked for a document I don't have", text: $worry, axis: .vertical)
                .lineLimit(1...3)
                .submitLabel(.go)
                .onSubmit { router.start(worry, topics: topics) }
            Button {
                router.start(worry, topics: topics)
            } label: {
                Label("Find the right topic", systemImage: "arrow.turn.down.right")
            }
            .disabled(worry.trimmingCharacters(in: .whitespaces).isEmpty || router.outcome == .working)
            switch router.outcome {
            case .idle:
                EmptyView()
            case .working:
                HStack { ProgressView(); Text("Looking on this device…").foregroundStyle(Color.inkSecondary) }
            case .matched(let id, let method):
                if let topic = topics.first(where: { $0.id == id }) {
                    NavigationLink { HelpTopicView(topic: topic) } label: {
                        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                            Text("Suggested topic").font(.caption).bold().foregroundStyle(Color.inkSecondary)
                            Text(topic.title).font(.headline)
                            Text(topic.summary).font(.subheadline).foregroundStyle(Color.inkSecondary)
                        }
                    }
                    Text(method == .onDevice
                         ? "Picked by Apple's on-device model from this app's topics. Nothing left your phone. The guidance itself is written and sourced, not generated."
                         : "Matched by keywords. The guidance is written and sourced, not generated.")
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                }
            case .noMatch(let note):
                VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                    if let note { Text(note).font(.footnote).foregroundStyle(Color.inkSecondary) }
                    Text("No single topic fits. Browse the topics below, or save this as a question for a university desk.")
                }
            }
        } header: {
            Text("What's worrying you?")
        } footer: {
            switch router.modelStatus {
            case .available: Text("Uses Apple's on-device model when available. Works offline.")
            case .unavailable(let why): Text("\(why). Keyword matching is used instead; it works offline.")
            }
        }
        .task { await router.refreshAvailability() }
        .onChange(of: worry) { _, new in router.textChanged(new) }
    }
}
