import Foundation

/// All facts are read from the bundled guide. A practice question is a line
/// for the student to ask, never evidence that an office accepts a document.
struct GiuliaReply: Equatable, Sendable {
    let title: String
    let message: String
    let question: String?
    let sources: [SourceRecord]

    static let noMatch = Self(
        title: "Let’s narrow it down",
        message: "I can help with arrival paperwork, health cover, housing or meeting people in Turin. Which one is on your mind?",
        question: nil, sources: []
    )

    static func make(_ plan: GiuliaPlan, in guide: ContentRepository, profile: StudentProfile) -> Self {
        let subject = plan.subject
        guard let topic = guide.pack.helpTopics.first(where: { $0.id == subject.topic.rawValue }) else { return .noMatch }
        let term = subject.glossaryID.flatMap(guide.pack.term)
        let task = topic.taskIDs.first.flatMap(guide.task)
        let sources = guide.sources(term?.sourceIDs ?? task?.sourceIDs ?? [])
        let title = subject.title ?? term?.term ?? topic.title
        let question = subject.question

        func reply(_ text: String, line: String? = nil, evidence: [SourceRecord]? = nil) -> Self {
            Self(title: title, message: text, question: line, sources: evidence ?? sources)
        }

        switch plan.request {
        case .practice:
            return reply("Let’s practise one sentence. You can read it aloud or show it to someone.", line: question)
        case .findPeople:
            if subject == .lostReceipt {
                return reply("Start with the office handling your application. Ask them where to report a missing receipt before making another trip.",
                             line: "Which office can help me with a missing postal receipt?")
            }
            let people = guide.resources(topic.resourceIDs, for: profile)
            if let place = people.first, [.taxCode, .permitKit, .permitCard, .housing, .community].contains(subject) {
                return reply("\(place.name)\n\(place.summary)",
                             line: subject == .community ? place.suggestedQuestions.first ?? question : question,
                             evidence: guide.sources(place.sourceIDs))
            }
            return reply(subject == .community
                         ? "Try your university’s student associations or ask about a buddy programme. I can help you break the ice."
                         : "Ask your university’s international office which desk handles this. The people listed here depend on your university.",
                         line: question)
        case .whatToBring:
            if [.taxCode, .permitKit, .appointment, .healthCover].contains(subject),
               let task, !task.whatToBring.isEmpty {
                let items = task.whatToBring.prefix(3).map { "• \($0.title)" }.joined(separator: "\n")
                return reply("A few items from the Turin guide for new non-EU students. Check the full list with your office.\n\n\(items)",
                             line: "Could you write down the full list for my situation?", evidence: guide.sources(task.sourceIDs))
            }
            return reply("Let’s ask for the list in writing so you can check it before you leave.",
                         line: "Which documents should I bring for this visit?")
        case .originalOrCopy:
            return reply("Try naming the paper and checking the version. You can also use Check together at the desk.",
                         line: "For \(subject.object), do you need the original, a copy, or both?")
        case .whenAndWhere:
            return reply("I can’t see your booking or confirm a deadline. Ask the office to write down the details.",
                         line: "Could you write down the date, time and address for me?")
        case .explain:
            switch subject {
            case .postalReceipt:
                return reply("If you mean the postal receipt, here’s the difference. \(term?.plain ?? topic.summary)", line: question)
            case .lostReceipt:
                return reply("Let’s ask the office how to report the missing receipt. Avoid sharing its number here.", line: question)
            case .receiptAtHome:
                return reply("You can explain where the receipt is and ask what to do next. \(term?.plain ?? topic.summary)", line: question)
            case .missingDocument:
                return reply("Start with the exact name of the missing paper. Ask someone at the desk to write it down.", line: question)
            case .community:
                return reply("Meeting people in a new city can take time. A student association or a campus buddy can be a good first conversation.", line: question)
            default:
                return reply(term?.plain ?? task?.summary ?? topic.summary, line: question)
            }
        }
    }
}

private extension GiuliaSubject {
    var glossaryID: String? {
        switch self {
        case .taxCode: "codice-fiscale"
        case .permitKit: "kit"
        case .permitCard: "permesso"
        case .postalReceipt, .lostReceipt, .receiptAtHome: "ricevuta"
        case .passport: "passport"
        case .appointment: "appointment"
        default: nil
        }
    }

    var title: String? {
        switch self {
        case .lostReceipt: "Missing postal receipt"
        case .receiptAtHome: "Receipt at home"
        case .postalReceipt: "Postal receipt"
        case .appointment: "Fingerprinting appointment"
        default: nil
        }
    }

    var object: String {
        switch self {
        case .taxCode: "the tax code document"
        case .permitKit: "the permit kit"
        case .permitCard: "the permit card"
        case .postalReceipt, .lostReceipt, .receiptAtHome: "the postal receipt"
        case .passport: "the passport"
        case .appointment: "the appointment letter"
        case .healthCover: "proof of health cover"
        default: "this document"
        }
    }

    var question: String {
        switch self {
        case .taxCode: "Could you help me check how to request my first Italian tax code?"
        case .permitKit: "Could we check my permit kit together before I hand it in?"
        case .permitCard: "Which document can I show while I wait for my permit?"
        case .postalReceipt: "Can I use the postal receipt for this request?"
        case .lostReceipt: "What should I do if I’ve lost my postal receipt?"
        case .receiptAtHome: "My receipt is at home. Can you tell me what to do next?"
        case .appointment: "Could you show me where to find my appointment details?"
        case .passport: "Which pages of my passport do you need?"
        case .healthCover: "Could you check which proof of health cover applies to me?"
        case .housing: "Where can I ask about student accommodation in Turin?"
        case .community: "I’m new to Turin. Would you like to grab a coffee after class?"
        case .missingDocument, .unrelated: "Could you write down the name of the document?"
        }
    }
}
