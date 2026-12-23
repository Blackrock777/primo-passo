import SwiftUI

struct JourneyListView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        NavigationStack {
            List {
                if let content = model.content {
                    let state = model.personal
                    if !type.isAccessibilitySize {
                        StoryArt(scene: .skyline)
                            .frame(maxWidth: 620)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                    if model.taskAccess == .reference {
                        Section {
                            Label(referenceBanner, systemImage: "book.closed")
                                .font(.subheadline)
                        }
                    }
                    Section {
                        ForEach(JourneyEngine.pilotOrder.compactMap(content.task)) { task in
                            NavigationLink { TaskDetailView(task: task) } label: {
                                VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                                    Label(task.shortTitle, systemImage: task.symbol).font(.headline)
                                    if model.taskAccess == .personal {
                                        HStack {
                                            StatusBadge(status: state.status(of: task.id))
                                            if model.engine?.isBlocked(task, in: state) == true {
                                                Label("After an earlier step", systemImage: "lock").font(.caption)
                                                    .foregroundStyle(Color.inkSecondary)
                                            }
                                        }
                                    } else {
                                        Text("Reference").font(.caption).foregroundStyle(Color.inkSecondary)
                                    }
                                }
                                .padding(.vertical, Theme.Spacing.tight)
                            }
                        }
                    } header: {
                        Text(model.taskAccess == .personal ? "Your steps" : "Reference: first non-EU application in Turin")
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

    private var referenceBanner: String {
        model.route == .needsMoreInfo
            ? "Answer \"Your situation\" on Today to track these steps. Until then they are reference only."
            : "These steps are written for a first-time non-EU student in Turin. They may not apply to you, so they are read-only."
    }
}

struct TaskDetailView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("oneStepAtATime") private var oneStep = false
    @State private var stepIndex = 0
    let task: JourneyTask

    private var editable: Bool { model.taskAccess == .personal && model.canWrite }
    private var isPoliTO: Bool { model.personal.profile.isPoliTO }

    private struct Section: Identifiable { let id: String; let symbol: String; let content: AnyView }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                Text(task.title).font(.title2).bold().accessibilityAddTraits(.isHeader)
                Text(task.summary).foregroundStyle(Color.inkSecondary)
                if model.taskAccess == .reference {
                    Label("Reference only — not tracked for your situation.", systemImage: "book.closed")
                        .font(.subheadline).bold().foregroundStyle(Color.terracotta)
                } else {
                    statusPicker
                }
                let all = sections
                if oneStep {
                    let i = min(stepIndex, all.count - 1)
                    Text("Step \(i + 1) of \(all.count)").font(.footnote).foregroundStyle(Color.inkSecondary)
                    card(all[i])
                    HStack {
                        Button("Previous", systemImage: "chevron.left") { stepIndex = max(0, i - 1) }.disabled(i == 0)
                        Spacer()
                        Button("Next", systemImage: "chevron.right") { stepIndex = min(all.count - 1, i + 1) }.disabled(i == all.count - 1)
                    }
                    .buttonStyle(.bordered)
                } else {
                    ForEach(all) { card($0) }
                }
            }
            .foregroundStyle(Color.ink)
            .padding(Theme.Spacing.page)
            .frame(maxWidth: Theme.readableWidth).frame(maxWidth: .infinity)
        }
        .background(Color.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Toggle(isOn: $oneStep) { Label("One step at a time", systemImage: "square.stack") }
                    .toggleStyle(.button)
            }
        }
    }

    private var sections: [Section] {
        guard let pack = model.content?.pack else { return [] }
        var out: [Section] = [Section(id: "Why this matters", symbol: "lightbulb", content: AnyView(
            VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                Text(task.whyItMatters)
                GlossaryChips(ids: task.glossaryIDs, pack: pack)
            }))]
        if !task.whatToBring.isEmpty {
            out.append(Section(id: "What to bring", symbol: "bag", content: AnyView(
                VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                    ForEach(task.whatToBring) { item in
                        ChecklistRow(item: item, state: JourneyEngine.has(item, taskID: task.id, in: model.personal),
                                     showPoliToNote: isPoliTO, editable: editable) { have in
                            model.setHas(have, item: item, taskID: task.id)
                        }
                    }
                    if model.taskAccess == .personal && JourneyEngine.isChecklistReady(task, in: model.personal) {
                        Label("Checklist ready. This is your preparation — not an official result.", systemImage: "checkmark.seal")
                            .font(.subheadline).foregroundStyle(Color.sage)
                    }
                })))
        }
        let steps = task.whatToDo.filter { isPoliTO || !$0.isPoliToOnly }
        out.append(Section(id: "What to do", symbol: "list.number", content: AnyView(
            VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, step in Text("\(i + 1). \(step.text)") }
                if !isPoliTO && task.whatToDo.contains(where: \.isPoliToOnly) {
                    Text("Some university-specific steps are shown only to PoliTO students.")
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                }
            })))
        if let say = task.whatToSay {
            out.append(Section(id: "What to say", symbol: "text.bubble", content: AnyView(Text(say))))
        }
        out.append(Section(id: "What happens next", symbol: "arrow.forward", content: AnyView(Text(task.whatHappensNext))))
        if let cost = task.costNote { out.append(Section(id: "Costs", symbol: "eurosign", content: AnyView(Text(cost)))) }
        out.append(Section(id: "Who can help", symbol: "person.2", content: AnyView(
            NavigationLink("See who can help with this") { TaskSupportView(taskID: task.id) })))
        out.append(Section(id: "Source and review date", symbol: "doc.text.magnifyingglass", content: AnyView(
            VStack(alignment: .leading, spacing: Theme.Spacing.medium) {
                ForEach(model.content?.sources(task.sourceIDs) ?? []) { SourceRow(source: $0) }
            })))
        return out
    }

    private func card(_ s: Section) -> some View {
        NotebookCard {
            Label(s.id, systemImage: s.symbol).font(.headline).foregroundStyle(Color.sage).accessibilityAddTraits(.isHeader)
            s.content
        }
    }

    private var statusPicker: some View {
        Picker("My status", selection: Binding(
            get: { model.personal.status(of: task.id) },
            set: { model.setStatus($0, for: task.id) })) {
            Label("Not answered", systemImage: "circle.dotted").tag(TaskStatus?.none)
            ForEach(TaskStatus.allowed(for: task.kind), id: \.self) { Label($0.label, systemImage: $0.symbol).tag(TaskStatus?.some($0)) }
        }
        .pickerStyle(.menu)
        .disabled(!model.canWrite)
    }
}

/// Support relevant to one task — the destination of every "Get help" action.
struct TaskSupportView: View {
    @Environment(AppModel.self) private var model
    let taskID: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                if let content = model.content, let task = content.task(taskID) {
                    Text("Who can help with: \(task.shortTitle)").font(.title2).bold()
                    let resources = content.resources(task.resourceIDs, for: model.personal.profile)
                    if resources.isEmpty {
                        Text("Ask your university's international office. University-specific services appear when your institution is set.")
                    }
                    ForEach(resources) { r in
                        ResourceCard(resource: r, sources: content.sources(r.sourceIDs)) { q in
                            if model.saveQuestion(q, resourceID: r.id) {
                                model.notice = AppNotice(title: "Question saved", message: "Find it in Help under \"My questions and notes\".")
                            }
                        }
                    }
                    if content.hiddenPoliToResourceCount(task.resourceIDs, for: model.personal.profile) > 0 {
                        Text("Some services are only for PoliTO students and are hidden because your institution is not set to PoliTO.")
                            .font(.footnote).foregroundStyle(Color.inkSecondary)
                    }
                }
            }
            .foregroundStyle(Color.ink)
            .padding(Theme.Spacing.page)
            .frame(maxWidth: Theme.readableWidth).frame(maxWidth: .infinity)
        }
        .background(Color.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}
