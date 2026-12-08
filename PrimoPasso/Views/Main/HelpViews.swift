import SwiftUI

struct HelpView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var noteDraft = ""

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
                        Button("Save") { if model.saveQuestion(noteDraft, resourceID: "community") { noteDraft = "" } }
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
                ForEach(model.content?.pack.story.momentParagraphs ?? [], id: \.self) { Text($0) }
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
