import SwiftUI

struct AppointmentEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let existing: Appointment?

    @State private var title = ""
    @State private var place = ""
    @State private var taskID: String?
    @State private var day = Date()
    @State private var time = Date()
    @State private var reminders: Set<ReminderOffset> = []
    @State private var saving = false
    @State private var outcome: ReminderOutcome?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("Recording an appointment does not book it. Copy the date and time from your official confirmation.",
                          systemImage: "info.circle")
                        .font(.subheadline)
                }
                Section("Appointment") {
                    TextField("What is it? e.g. Questura fingerprinting", text: $title)
                    TextField("Where? (optional)", text: $place)
                    Picker("Related step", selection: $taskID) {
                        Text("None").tag(String?.none)
                        ForEach(model.content?.pack.tasks ?? []) { Text($0.shortTitle).tag(String?.some($0.id)) }
                    }
                }
                Section {
                    DatePicker("Date", selection: $day, displayedComponents: .date)
                    DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                    if case .ambiguous = draft.resolution {
                        Label("Clocks go back that night, so this time happens twice. We use the first one — check your confirmation.",
                              systemImage: "exclamationmark.triangle").font(.footnote)
                    }
                } header: { Text("When (Italy time)") }
                Section {
                    ForEach(ReminderOffset.allCases, id: \.self) { r in
                        Toggle(r.label, isOn: Binding(get: { reminders.contains(r) },
                                                      set: { on in if on { reminders.insert(r) } else { reminders.remove(r) } }))
                    }
                } header: { Text("Remind me") } footer: {
                    Text("Choosing a reminder may ask for notification permission. If notifications are off, reminders still show inside the app. Notification text never includes your documents or office.")
                }
                if let outcome { Section { Text(describe(outcome)).font(.subheadline) } }
            }
            .navigationTitle(existing == nil ? "Record appointment" : "Edit appointment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { if outcome == nil {
                        Button("Cancel", role: .cancel) { dismiss() }
                    } else {
                        Button(role: .close) { dismiss() }
                    } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saving = true
                        Task {
                            if let result = await model.saveAppointment(draft) {
                                outcome = result
                                if case .scheduled = result { dismiss() }
                                if result == .noneRequested { dismiss() }
                            }
                            saving = false
                        }
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || saving || outcome != nil)
                }
            }
            .onAppear(perform: load)
        }
    }

    private var draft: Appointment {
        let d = RomeTime.calendarDay(for: day)
        let c = RomeTime.calendar.dateComponents([.hour, .minute], from: time)
        return Appointment(id: existing?.id ?? stableNewID, title: title.trimmingCharacters(in: .whitespaces),
                           place: place, taskID: taskID, day: d, hour: c.hour ?? 9, minute: c.minute ?? 0,
                           isSample: false, reminders: ReminderOffset.allCases.filter(reminders.contains))
    }

    @State private var stableNewID = UUID()

    private func load() {
        guard let e = existing else {
            time = RomeTime.date(day: RomeTime.calendarDay(for: Date()), hour: 9, minute: 0) ?? Date()
            return
        }
        title = e.title; place = e.place; taskID = e.taskID
        reminders = Set(e.reminders)
        if let d = RomeTime.date(day: e.day, hour: 12, minute: 0) { day = d }
        if let t = RomeTime.date(day: e.day, hour: e.hour, minute: e.minute) { time = t }
    }

    private func describe(_ o: ReminderOutcome) -> String {
        switch o {
        case .scheduled(let n): "Saved. \(n) reminder(s) scheduled."
        case .denied: "Saved. Notifications are off, so your reminders will show in the app only. You can turn notifications on in Settings."
        case .noneRequested: "Saved without reminders."
        case .nothingInFuture: "Saved. The reminder times have already passed, so none were scheduled."
        case .sampleNotScheduled: "Sample appointment — no reminders scheduled."
        case .failed(let why): "Saved, but reminders could not be scheduled (\(why)). They still show in the app."
        case .superseded: "Saved. A newer change replaced these reminders."
        }
    }
}

struct AppointmentDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let appointmentID: UUID
    @State private var editing = false
    @State private var recordingVisit = false
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.regular) {
                if let a = model.personal.appointments.first(where: { $0.id == appointmentID }) {
                    NotebookCard {
                        Text(a.title).font(.title2).bold()
                        if let d = a.date { Text("\(RomeTime.format(d, style: .complete)) · Italy time") }
                        if !a.place.isEmpty { Text(a.place).foregroundStyle(Color.inkSecondary) }
                        Text("Recorded by you. Primo Passo did not book this.").font(.footnote).foregroundStyle(Color.inkSecondary)
                    }
                    NotebookCard {
                        Text("Reminders").font(.headline)
                        if a.reminders.isEmpty { Text("None chosen.") }
                        ForEach(a.reminders, id: \.self) { r in
                            if let when = RomeTime.reminderDate(for: a, offset: r) {
                                Label("\(r.label): \(RomeTime.format(when))", systemImage: "bell")
                            }
                        }
                    }
                    if let id = a.taskID, let task = model.content?.task(id) {
                        NavigationLink { TaskDetailView(task: task) } label: {
                            Label("What to bring: \(task.shortTitle)", systemImage: "bag")
                        }
                        .font(.headline)
                    }
                    if let d = a.date, d < model.clock.now {
                        Button { recordingVisit = true } label: {
                            Label("What did they ask you to do next?", systemImage: "square.and.pencil")
                        }
                        .buttonStyle(PrimaryButtonStyle(tint: .sage))
                    }
                    HStack {
                        Button("Edit") { editing = true }.buttonStyle(SecondaryButtonStyle())
                        Button("Delete", role: .destructive) { confirmDelete = true }.buttonStyle(SecondaryButtonStyle())
                    }
                    .disabled(!model.canWrite)
                    .sheet(isPresented: $editing) { AppointmentEditor(existing: a) }
                } else {
                    ContentUnavailableView("Appointment removed", systemImage: "calendar.badge.minus")
                }
            }
            .foregroundStyle(Color.ink)
            .padding(Theme.Spacing.page)
            .frame(maxWidth: Theme.readableWidth).frame(maxWidth: .infinity)
        }
        .background(Color.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $recordingVisit) { AfterVisitView() }
        .confirmationDialog("Delete this appointment and its reminders?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { if model.deleteAppointment(appointmentID) { dismiss() } }
        }
    }
}

// MARK: - After the visit

struct AfterVisitView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var kind: StaffInstruction.Kind?
    @State private var detail = ""
    @State private var documentID: String?
    @State private var addAppointment = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(StaffInstruction.Kind.allCases, id: \.self) { k in
                        Button { kind = k } label: {
                            HStack {
                                Label(k.label, systemImage: k.symbol)
                                Spacer()
                                if kind == k { Image(systemName: "checkmark").accessibilityLabel("Selected") }
                            }
                        }
                        .foregroundStyle(Color.ink)
                    }
                } header: { Text("What did they ask you to do next?") } footer: {
                    Text("This records what staff told you. It is kept separate from the app's sourced guidance — their instruction for your case comes first.")
                }
                if let kind {
                    Section("Details") {
                        if kind == .bringDocument, let docs = model.content?.pack.phrases.documents {
                            Picker("Document", selection: $documentID) {
                                Text("Something else").tag(String?.none)
                                ForEach(docs) { Text($0.title).tag(String?.some($0.id)) }
                            }
                        }
                        TextField(placeholder(kind), text: $detail, axis: .vertical)
                        if kind == .attendAppointment {
                            Text("After saving, you can record the appointment date from your paperwork.").font(.footnote)
                        }
                        if kind == .askUniversityDesk {
                            Text("Your question is also saved in Help, ready to ask the desk.").font(.footnote)
                        }
                    }
                }
            }
            .navigationTitle("After the visit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.buttonStyle(.glassProminent).disabled(kind == nil || (kind == .note && detail.trimmingCharacters(in: .whitespaces).isEmpty))
                }
            }
            .sheet(isPresented: $addAppointment, onDismiss: { dismiss() }) { AppointmentEditor(existing: nil) }
        }
    }

    private func placeholder(_ k: StaffInstruction.Kind) -> String {
        switch k {
        case .bringDocument: "What exactly did they ask for?"
        case .attendAppointment: "What is the appointment for?"
        case .askUniversityDesk: "What should you ask?"
        case .note: "Write a note"
        }
    }

    private func save() {
        guard let kind else { return }
        let docTitle = documentID.flatMap { model.content?.pack.document($0)?.title }
        let text = [docTitle, detail.trimmingCharacters(in: .whitespacesAndNewlines)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " — ")
        guard model.addInstruction(kind, detail: text, documentID: documentID) else { return }
        if kind == .askUniversityDesk, !detail.isEmpty {
            model.saveQuestion(detail, resourceID: model.personal.profile.isPoliTO ? "polito-immigration-desk" : SavedQuestion.ownQuestion)
        }
        if kind == .attendAppointment { addAppointment = true } else { dismiss() }
    }
}

struct InstructionsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        List {
            Section {
                ForEach(model.personal.instructions) { i in
                    VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                        Label(i.kind.label, systemImage: i.kind.symbol).font(.headline)
                        if !i.detail.isEmpty { Text(i.detail) }
                        Text("Recorded by you on \(i.recordedOn.day)/\(i.recordedOn.month)/\(i.recordedOn.year)")
                            .font(.caption).foregroundStyle(Color.inkSecondary)
                        Toggle("Done", isOn: Binding(get: { i.resolved }, set: { model.setInstructionResolved(i.id, $0) }))
                    }
                }
                .onDelete { idx in idx.map { model.personal.instructions[$0].id }.forEach { model.deleteInstruction($0) } }
            } header: { Text("What staff asked you to do") } footer: {
                Text("Recorded by you after a visit. Not sourced guidance from Primo Passo.")
            }
        }
        .navigationTitle("Staff instructions")
    }
}

// MARK: - Profile (route facts + progress answers written through transitions)

struct ProfileFormView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var profile = StudentProfile()
    @State private var answers = ProgressAnswers()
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
                    }
                }
                if JourneyEngine.route(for: profile) == .supportedPilot {
                    Section {
                        optionalPicker("Official tax code already assigned", $answers.hasOfficialTaxCode, [(true, "Yes"), (false, "No")])
                        optionalPicker("Permit application", $answers.permitStage, [
                            (.notStarted, "Not started"), (.preparingKit, "Preparing the kit"),
                            (.submitted, "Submitted at the post office"), (.fingerprintingAttended, "Fingerprinting attended")])
                        optionalPicker("Health cover", $answers.healthCover, [
                            (.notArranged, "Not arranged"), (.arranging, "Arranging it"), (.haveEvidence, "I have the receipt")])
                        optionalPicker("Housing", $answers.housing, [(.secured, "Secured"), (.searching, "Temporary or still searching")])
                    } header: { Text("Progress so far") } footer: {
                        Text("These update the same statuses shown in My Journey. \"Skip\" leaves them unchanged.")
                    }
                }
            }
            .navigationTitle("Your situation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        profile.arrivalDay = knowsArrival ? RomeTime.calendarDay(for: arrival) : nil
                        if model.updateProfile(profile, answers: answers) { dismiss() }
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(!model.canWrite)
                }
            }
            .onAppear {
                profile = model.personal.profile
                answers = ProgressAnswers.derive(from: model.personal)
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
