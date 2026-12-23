/// Two independent answers on one device. Neither side writes to the other
/// person's choice. Picking a different paper invalidates *both* format answers.
struct DeskCheck: Equatable, Sendable {
    enum Side: String, Sendable, CaseIterable {
        case student, staff

        var title: String { self == .student ? "Student" : "Office" }
    }

    enum Format: String, Sendable, CaseIterable, Identifiable {
        case original, copy, both
        var id: Self { self }

        var title: String {
            switch self {
            case .original: "Original"
            case .copy: "Copy"
            case .both: "Both"
            }
        }

        var description: String {
            switch self {
            case .original: "original"
            case .copy: "copy"
            case .both: "original and copy"
            }
        }
    }

    enum Result: Equatable, Sendable {
        case differentPapers(student: CounterPaper, staff: CounterPaper)
        case differentFormats(CounterPaper)
        case other
        case match(CounterPaper, Format)

        var title: String {
            switch self {
            case .differentPapers: "Different papers"
            case .differentFormats: "Same paper, different versions"
            case .other: "Ask for the name"
            case .match: "Both chose the same thing"
            }
        }

        var question: String {
            switch self {
            case .differentPapers(let student, let staff):
                "Do you mean the \(staff.noun) or the \(student.noun)?"
            case .differentFormats(let paper):
                "For the \(paper.noun), do I need the original, a copy, or both?"
            case .other:
                "Could you write down the name of the document?"
            case .match(let paper, let format):
                switch format {
                case .original: "Should I bring the original \(paper.noun)?"
                case .copy: "Should I bring a copy of the \(paper.noun)?"
                case .both: "Should I bring the original \(paper.noun) and a copy?"
                }
            }
        }

        /// Only a complete match can propose something to pack. Even this
        /// requires confirmation from the student on the private review screen.
        var packingNote: String? {
            guard case let .match(paper, format) = self else { return nil }
            return "\(paper.title) · \(format.description)"
        }
    }

    private var selections: [Side: CounterExchange.Selection] = [:]
    private var formats: [Side: Format] = [:]

    func selection(for side: Side) -> CounterExchange.Selection? { selections[side] }
    func format(for side: Side) -> Format? { formats[side] }

    mutating func select(_ selection: CounterExchange.Selection?, for side: Side) {
        guard selections[side] != selection else { return }
        selections[side] = selection
        formats.removeAll()
    }

    var commonPaper: CounterPaper? {
        guard case let .paper(paper) = selections[.staff], selections[.student] == .paper(paper) else { return nil }
        return paper
    }

    mutating func selectFormat(_ format: Format, for side: Side) {
        guard commonPaper != nil else { return }
        formats[side] = format
    }

    var result: Result? {
        if selections.values.contains(.other) { return .other }
        guard case let .paper(student) = selections[.student],
              case let .paper(staff) = selections[.staff] else { return nil }
        guard student == staff else { return .differentPapers(student: student, staff: staff) }
        guard let mine = formats[.student], let theirs = formats[.staff] else { return nil }
        return mine == theirs ? .match(student, mine) : .differentFormats(student)
    }

    /// Fictional example with a deliberate misunderstanding, usable solo.
    static var practice: Self {
        var sample = Self()
        sample.select(.paper(.passport), for: .student)
        sample.select(.paper(.passport), for: .staff)
        sample.selectFormat(.original, for: .student)
        sample.selectFormat(.both, for: .staff)
        return sample
    }
}
