import SwiftUI

struct AppointmentEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let existing: Appointment?
    /// Called once the appointment is saved (whatever happened to its reminders).
    var onSaved: ((UUID) -> Void)? = nil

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
                                onSaved?(draft.id)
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
        case .delayed: "Saved. The system has not confirmed the reminders yet; they will be set when it responds. They show in the app either way."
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
                    let toBring = model.personal.instructions.filter {
                        !$0.resolved && $0.kind == .bringDocument && $0.forAppointmentID == a.id
                    }
                    if !toBring.isEmpty, let engine = model.engine {
                        NotebookCard {
                            Text("Staff asked you to bring").font(.headline)
                            ForEach(toBring) { i in
                                NavigationLink { InstructionDetailView(instructionID: i.id) } label: {
                                    Label(engine.thing(for: i), systemImage: "doc.badge.plus").frame(minHeight: 44, alignment: .leading)
                                }
                            }
                            Text("Recorded by you after a visit.").font(.footnote).foregroundStyle(Color.inkSecondary)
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
            if model.followUpInstruction(for: appointmentID) != nil {
                // Recorded for "come back for an appointment": say whether that visit still has to happen.
                Button("Delete, and ask me for the new date", role: .destructive) {
                    if model.deleteAppointment(appointmentID, followUp: .recordAgain) { dismiss() }
                }
                Button("Delete, the visit is no longer needed", role: .destructive) {
                    if model.deleteAppointment(appointmentID, followUp: .noLongerNeeded) { dismiss() }
                }
            } else {
                Button("Delete", role: .destructive) { if model.deleteAppointment(appointmentID) { dismiss() } }
            }
        }
    }
}

// MARK: - After the visit

/// Record what staff asked, see the next step it becomes, save it. Today then shows that step.
struct AfterVisitView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var kind: StaffInstruction.Kind?
    @State private var detail = ""
    @State private var documentID: String?
    @State private var hasReadyBy = false
    @State private var readyBy = Date()
    @State private var forAppointmentID: UUID?
    @State private var recordAppointmentFor: PendingFollowUp?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(StaffInstruction.Kind.allCases, id: \.self) { k in
                        Button { kind = k } label: {
                            HStack {
                                Label(k.label, systemImage: k.symbol).multilineTextAlignment(.leading)
                                Spacer()
                                if kind == k { Image(systemName: "checkmark").accessibilityHidden(true) }
                            }
                            .frame(minHeight: 44)
                        }
                        .foregroundStyle(Color.ink)
                        .accessibilityAddTraits(kind == k ? .isSelected : [])
                    }
                } header: { Text("What did they ask you to do next?") } footer: {
                    Text("This records what staff told you. It is kept separate from the app's sourced guidance; their instruction for your case comes first.")
                }
                if let kind {
                    Section("What was said") {
                        if kind == .bringDocument, let docs = model.content?.pack.phrases.documents {
                            Picker("Document", selection: $documentID) {
                                Text("Something else").tag(String?.none)
                                ForEach(docs) { Text($0.title).tag(String?.some($0.id)) }
                            }
                        }
                        TextField(placeholder(kind), text: $detail, axis: .vertical)
                        if kind == .bringDocument {
                            Toggle("Have it ready by a date", isOn: $hasReadyBy)
                            if hasReadyBy { DatePicker("Ready by", selection: $readyBy, displayedComponents: .date) }
                            if !upcoming.isEmpty {
                                Picker("For a visit", selection: $forAppointmentID) {
                                    Text("Not linked").tag(UUID?.none)
                                    ForEach(upcoming) { Text($0.title).tag(UUID?.some($0.id)) }
                                }
                            }
                        }
                    }
                    Section("Your next step") {
                        if let action = preview {
                            Label { VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                                Text(action.title).bold()
                                Text(action.reason).font(.subheadline).foregroundStyle(Color.inkSecondary)
                            } } icon: { Image(systemName: "arrow.right.circle.fill").foregroundStyle(Color.sage) }
                            Text("Shown on Today until you mark it done.").font(.footnote)
                        } else {
                            Text("Saved as a note. It does not change your next step.").font(.subheadline)
                        }
                    }
                }
            }
            .navigationTitle("After my visit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.buttonStyle(.glassProminent)
                        .disabled(kind == nil || (kind == .note && trimmed.isEmpty) || !model.canWrite)
                }
            }
            // Cancelling the editor keeps the instruction: Today then offers "Record the date" again.
            .sheet(item: $recordAppointmentFor, onDismiss: { dismiss() }) { pending in
                AppointmentEditor(existing: nil) { apptID in model.linkFollowUp(instructionID: pending.id, appointmentID: apptID) }
            }
        }
    }

    private var trimmed: String { detail.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var upcoming: [Appointment] {
        model.personal.appointments.filter { ($0.date ?? .distantPast) > model.clock.now }
            .sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
    }

    private var draft: StaffInstruction? {
        guard let kind else { return nil }
        return StaffInstruction(id: UUID(), kind: kind, detail: trimmed, taskID: nil,
                                documentID: kind == .bringDocument ? documentID : nil,
                                recordedOn: RomeTime.calendarDay(for: model.clock.now), resolved: false,
                                forAppointmentID: kind == .bringDocument ? forAppointmentID : nil,
                                prepareBy: kind == .bringDocument && hasReadyBy ? RomeTime.calendarDay(for: readyBy) : nil)
    }

    private var preview: NextAction? { draft.flatMap { model.engine?.instructionAction($0) } }

    private func placeholder(_ k: StaffInstruction.Kind) -> String {
        switch k {
        case .bringDocument: "What exactly did they ask for?"
        case .attendAppointment: "What is the appointment for?"
        case .askUniversityDesk: "What should you ask, and whom?"
        case .note: "Write what happened, or what you are unsure about"
        }
    }

    private func save() {
        guard let d = draft, let id = model.addInstruction(d.kind, detail: d.detail, documentID: d.documentID,
                                                        prepareBy: d.prepareBy, forAppointmentID: d.forAppointmentID)
        else { return }
        if d.kind == .askUniversityDesk, !d.detail.isEmpty {
            model.saveQuestion(d.detail, resourceID: model.personal.profile.isPoliTO ? "polito-immigration-desk" : SavedQuestion.ownQuestion)
        }
        if d.kind == .attendAppointment { recordAppointmentFor = PendingFollowUp(id: id) } else { dismiss() }
    }
}

/// The instruction waiting for its appointment to be recorded (drives the editor sheet).
private struct PendingFollowUp: Identifiable { let id: UUID }

/// Every recorded instruction: open ones first, then done ones, each editable.
struct InstructionsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let open = model.personal.instructions.filter { !$0.resolved }
        let done = model.personal.instructions.filter(\.resolved)
        List {
            Section {
                ForEach(open) { row($0) }
                    .onDelete { idx in idx.map { open[$0].id }.forEach { model.deleteInstruction($0) } }
            } header: { Text("To do") } footer: {
                Text("Recorded by you after a visit. Not sourced guidance from Primo Passo.")
            }
            if !done.isEmpty {
                Section("Done") {
                    ForEach(done) { row($0) }
                        .onDelete { idx in idx.map { done[$0].id }.forEach { model.deleteInstruction($0) } }
                }
            }
        }
        .overlay { if model.personal.instructions.isEmpty { ContentUnavailableView("Nothing recorded yet", systemImage: "list.bullet.clipboard") } }
        .navigationTitle("After my visits")
    }

    private func row(_ i: StaffInstruction) -> some View {
        NavigationLink { InstructionDetailView(instructionID: i.id) } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                Label(i.kind.label, systemImage: i.kind.symbol).font(.headline)
                if let e = model.engine, i.kind == .bringDocument { Text(e.thing(for: i)) }
                else if !i.detail.isEmpty { Text(i.detail) }
                Text("Recorded on \(i.recordedOn.day)/\(i.recordedOn.month)/\(i.recordedOn.year)")
                    .font(.caption).foregroundStyle(Color.inkSecondary)
            }
        }
    }
}

/// One recorded instruction: what it asks, edit it, finish it, or record the appointment it asks for.
/// The editor holds only the fields it owns (`InstructionEdit`); Done and the follow-up link are
/// always read live, so saving an older draft cannot undo them.
struct InstructionDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let instructionID: UUID
    @State private var edit: AppModel.InstructionEdit?
    @State private var hasReadyBy = false
    @State private var readyBy = Date()
    @State private var recordingAppointment = false
    @State private var confirmDelete = false

    private var stored: StaffInstruction? { model.personal.instructions.first { $0.id == instructionID } }

    var body: some View {
        Form {
            if let i = stored, let engine = model.engine {
                let recorded = JourneyEngine.hasRecordedFollowUp(i, model.personal)
                Section {
                    Label(i.kind.label, systemImage: i.kind.symbol).font(.headline)
                    if !i.resolved && !recorded, let action = engine.instructionAction(i) {
                        Text(action.title).bold()
                        Text(action.reason).font(.subheadline).foregroundStyle(Color.inkSecondary)
                    }
                } footer: { Text("Recorded by you after a visit. Not sourced guidance from Primo Passo.") }

                if edit != nil {
                    Section("What was said") {
                        if i.kind == .bringDocument, let docs = model.content?.pack.phrases.documents {
                            Picker("Document", selection: binding(\.documentID)) {
                                Text("Something else").tag(String?.none)
                                ForEach(docs) { Text($0.title).tag(String?.some($0.id)) }
                            }
                        }
                        TextField("Details", text: binding(\.detail), axis: .vertical)
                        if i.kind == .bringDocument {
                            Toggle("Have it ready by a date", isOn: $hasReadyBy)
                            if hasReadyBy { DatePicker("Ready by", selection: $readyBy, displayedComponents: .date) }
                        }
                        Button("Save changes") { saveEdits() }
                            .disabled(edited == AppModel.InstructionEdit(i) || !model.canWrite)
                    }
                }

                if i.kind == .attendAppointment {
                    Section {
                        if recorded, let apptID = i.followUpAppointmentID {
                            NavigationLink("Open the appointment you recorded") { AppointmentDetailView(appointmentID: apptID) }
                            Button("Record a different date", systemImage: "calendar.badge.plus") { recordingAppointment = true }
                                .disabled(!model.canWrite)
                        } else {
                            Button("Record the date from your paperwork", systemImage: "calendar.badge.plus") { recordingAppointment = true }
                                .disabled(!model.canWrite)
                        }
                    } header: { Text("The appointment") } footer: {
                        if recorded { Text("A different date is linked instead; the earlier appointment stays in your list until you delete it.") }
                    }
                }

                Section {
                    Toggle("Done", isOn: Binding(get: { i.resolved }, set: { model.setInstructionResolved(i.id, $0) }))
                        .disabled(!model.canWrite)
                } footer: {
                    Text(i.kind == .attendAppointment
                         ? "Turning this off means you need to record the date again. Done does not mark an official step complete."
                         : "Marking this done does not mark an official step complete, and does not record that you have a document.")
                }

                Section {
                    Button("Delete", role: .destructive) { confirmDelete = true }.disabled(!model.canWrite)
                }
            } else {
                ContentUnavailableView("Removed", systemImage: "trash")
            }
        }
        .navigationTitle("After my visit")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .sheet(isPresented: $recordingAppointment) {
            AppointmentEditor(existing: nil) { apptID in model.linkFollowUp(instructionID: instructionID, appointmentID: apptID) }
        }
        .confirmationDialog("Delete this instruction?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { if model.deleteInstruction(instructionID) { dismiss() } }
        }
    }

    private var edited: AppModel.InstructionEdit? {
        guard var e = edit else { return nil }
        e.prepareBy = hasReadyBy ? RomeTime.calendarDay(for: readyBy) : nil
        e.detail = e.detail.trimmingCharacters(in: .whitespacesAndNewlines)
        return e
    }

    private func binding<T>(_ path: WritableKeyPath<AppModel.InstructionEdit, T>) -> Binding<T> {
        Binding(get: { edit![keyPath: path] }, set: { edit![keyPath: path] = $0 })
    }

    private func load() {
        guard let i = stored else { return }
        edit = AppModel.InstructionEdit(i)
        hasReadyBy = i.prepareBy != nil
        if let d = i.prepareBy, let date = RomeTime.date(day: d, hour: 12, minute: 0) { readyBy = date }
    }

    /// On failure the draft stays as typed, so nothing is lost; the model's notice explains why.
    private func saveEdits() {
        if let e = edited, model.editInstruction(instructionID, e) { load() }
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
    /// First setup asks only what decides the route; progress questions are optional, for later.
    @State private var showProgress = false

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
                        Toggle("I have already started some steps", isOn: $showProgress.animation())
                    } footer: {
                        Text("Optional. Leave this off if you have just arrived; you can answer later from \"Review my answers\".")
                    }
                }
                if JourneyEngine.route(for: profile) == .supportedPilot && showProgress {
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
            // Hiding the questions again discards unsaved answers there, so nothing hidden is saved.
            .onChange(of: showProgress) { _, on in if !on { answers = ProgressAnswers.derive(from: model.personal) } }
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
                showProgress = answers != ProgressAnswers()   // returning students see what they answered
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
