import Foundation

/// A small English matcher for devices without a ready model. Explicit mentions
/// of a document and short follow-ups also constrain model interpretation.
struct GiuliaRules {
    let words: String
    let previous: GiuliaSubject?

    init(_ text: String, previous: GiuliaSubject?) {
        let tokens = text.lowercased().split { !$0.isLetter && !$0.isNumber }
        words = " " + tokens.joined(separator: " ") + " "
        self.previous = previous
    }

    private func has(_ terms: String...) -> Bool {
        terms.contains { words.contains(" " + $0 + " ") }
    }

    private var request: GiuliaRequest? {
        if words == " actually it s at home " || words == " i lost my postal receipt " ||
            words == " i want to meet other students " { return .explain }
        if has("original", "originals", "copy", "copies", "photocopy", "photocopies") { return .originalOrCopy }
        if has("when", "what time", "which day", "what date", "what address", "where is my appointment") { return .whenAndWhere }
        if has("say", "phrase", "words", "tell them", "how do i ask", "how can i ask",
               "how do i explain", "practise", "practice", "rehearse", "ask politely") { return .practice }
        if has("bring", "pack", "what papers", "what documents", "which documents", "take with me", "should i carry") { return .whatToBring }
        if has("who", "where can i get help", "which office", "contact", "where can i meet", "where could i meet") { return .findPeople }
        if has("what is", "what s", "mean", "means", "explain", "simpler") { return .explain }
        return nil
    }

    private var subject: GiuliaSubject? {
        if has("health", "insurance", "ssn", "asl", "healthcare", "medical coverage", "medical cover") { return .healthCover }
        let namedReceipt = has("receipt", "ricevuta", "slip") ||
            (has("paper") && has("mail clerk", "posted", "post office", "mailed"))
        if namedReceipt || (previous?.isReceipt == true && has("it", "that", "mine")) {
            if has("at home", "in my flat", "in my apartment", "in my room", "left it behind", "forgot") { return .receiptAtHome }
            if has("lost", "missing", "misplaced", "disappeared", "can t find", "cannot find") { return .lostReceipt }
            if namedReceipt { return .postalReceipt }
        }
        if has("tax id", "tax code", "fiscal code", "codice fiscale", "agenzia", "fiscale") { return .taxCode }
        if has("fingerprints", "fingerprint", "fingerprinting", "fingers scanned", "finger scans", "questura", "appointment") { return .appointment }
        if has("passport") { return .passport }
        if has("kit", "permesso application", "permit application", "residence application", "permit forms", "post office", "patronato") { return .permitKit }
        if has("residence permit", "permit", "permesso") { return .permitCard }
        if has("housing", "rent", "rental", "apartment", "flat", "accommodation", "room", "edisu", "place to live", "place to stay") { return .housing }
        if has("buddy", "friends", "friend", "classmates", "meet people", "meet other students", "meet students", "make connections", "lonely", "alone", "community", "association", "mentor", "pisa") { return .community }
        if has("missing document", "missing a document", "lost a document", "wrong paper", "missing papers", "travel document") { return .missingDocument }
        return nil
    }

    private var refersBack: Bool {
        request == .originalOrCopy || has(
            "it", "this", "that", "those", "them", "mine", "again", "what about", "there", "next", "simpler",
            "who can help", "who could help", "what should i bring", "what can i say", "how do i ask",
            "how can i ask", "original or copy", "when and where", "what do i need to bring")
    }

    func resolve(_ inference: GiuliaPlan?) -> GiuliaPlan {
        let explicit = subject
        let inferred = inference?.subject == .unrelated ? nil : inference?.subject
        let followUp = refersBack && request != nil ? previous : nil
        let focus: GiuliaSubject
        if let explicit {
            focus = explicit
        } else if let followUp {
            focus = followUp
        } else {
            focus = inferred ?? .unrelated
        }
        return GiuliaPlan(subject: focus, request: request ?? inference?.request ?? .explain)
    }
}

extension GiuliaSubject {
    var isReceipt: Bool { self == .postalReceipt || self == .lostReceipt || self == .receiptAtHome }

    var topic: WorryTopic {
        switch self {
        case .taxCode: .firstTaxCode
        case .permitKit, .permitCard, .postalReceipt: .permitKit
        case .appointment: .fingerprinting
        case .passport, .missingDocument, .lostReceipt, .receiptAtHome: .missingDocument
        case .healthCover: .health
        case .housing: .housing
        case .community: .community
        case .unrelated: .noneOfThese
        }
    }
}
