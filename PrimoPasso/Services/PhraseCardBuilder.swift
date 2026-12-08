import Foundation

/// Facts the student has explicitly confirmed. Nothing is assumed.
struct PhraseFacts: Equatable, Sendable {
    var newlyArrived = false
    var firstTaxCode = false
    var permitNotIssued = false
    /// Only true when the student explicitly records that they submitted the permit application.
    var permitApplicationSubmitted = false
    /// IDs from PhraseLibrary.documents that the student says they have.
    var documentIDs: [String] = []
}

struct PhraseCard: Equatable, Sendable {
    let sentences: [String]
    let followUp: String
    var text: String { sentences.joined(separator: " ") }
}

/// Deterministic, authored-only card builder. Works with AI disabled.
enum PhraseCardBuilder {
    static func build(facts: PhraseFacts, library: PhraseLibrary) -> PhraseCard {
        var s: [String] = []
        if facts.newlyArrived { s.append(library.newlyArrived) }
        if facts.firstTaxCode { s.append(library.firstTaxCode) }
        if facts.permitApplicationSubmitted {
            s.append(library.permitSubmittedNotIssued)
        } else if facts.permitNotIssued {
            s.append(library.permitNotIssued)
        }
        // Preserve the library order so the card reads the same every time.
        let labels = library.documents.filter { facts.documentIDs.contains($0.id) }.map(\.label)
        if !labels.isEmpty {
            s.append(library.documentsIntro + " " + listSentence(labels) + ".")
        }
        s.append(library.closingQuestion)
        return PhraseCard(sentences: s, followUp: library.writeDownRequest)
    }

    static func listSentence(_ items: [String]) -> String {
        switch items.count {
        case 0: ""
        case 1: items[0]
        case 2: "\(items[0]) and \(items[1])"
        default: items.dropLast().joined(separator: ", ") + " and " + items.last!
        }
    }
}
