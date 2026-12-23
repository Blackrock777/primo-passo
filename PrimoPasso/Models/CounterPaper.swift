/// Illustrations can prompt a question. Choosing one never asserts possession,
/// changes a task, or records an instruction from an office.
enum CounterPaper: String, CaseIterable, Identifiable, Sendable {
    case kit, receipt = "ricevuta", permit = "permesso", appointment, passport

    static let storyPapers: [Self] = [.kit, .receipt, .permit]
    var id: String { rawValue }

    var title: String {
        switch self {
        case .kit: "Permit kit"
        case .receipt: "Postal receipt"
        case .permit: "Permit card"
        case .appointment: "Appointment letter"
        case .passport: "Passport"
        }
    }

    var noun: String { title.lowercased() }

    var storyClue: String {
        switch self {
        case .kit: "Sam sent the kit. Look for the paper Sam kept."
        case .receipt: "The receipt shows Sam applied."
        case .permit: "Staff asked for the card. Sam is still waiting for it."
        case .appointment: "The letter tells Sam when and where to go."
        case .passport: "This identifies Sam."
        }
    }

    var question: String {
        switch self {
        case .kit: "Do you mean the forms for the permit application?"
        case .receipt: "Do you mean the receipt from the post office?"
        case .permit: "Do you mean the residence permit card?"
        case .appointment: "Do you mean the letter with the appointment details?"
        case .passport: "Do you mean my passport?"
        }
    }
}

/// A temporary read-back exchanged between two people. A new selection
/// always discards the previous follow-up, including on the “other” path.
struct CounterExchange: Equatable {
    enum Request: CaseIterable, Identifiable {
        case format, place, time
        var id: Self { self }

        var title: String {
            switch self {
            case .format: "Original or copy?"
            case .place: "Which office?"
            case .time: "When?"
            }
        }

        var question: String {
            switch self {
            case .format: "Do I need the original, a copy, or both?"
            case .place: "Could you write down the office name and address?"
            case .time: "Could you write down the date and time?"
            }
        }
    }

    enum Selection: Equatable, Sendable {
        case paper(CounterPaper)
        case other
    }

    private(set) var selection: Selection?
    var request: Request?

    mutating func select(_ selection: Selection?) {
        self.selection = selection
        request = nil
    }

    var paper: CounterPaper? {
        if case .paper(let paper) = selection { return paper }
        return nil
    }

    var question: String? {
        guard let selection else { return nil }
        let first = switch selection {
        case .paper(let paper): paper.question
        case .other: "Could you write down the name of the document?"
        }
        guard let request else { return first }
        return first + " " + request.question
    }
}
