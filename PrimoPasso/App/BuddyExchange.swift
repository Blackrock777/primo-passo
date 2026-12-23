/// A scripted aside between two fictional students. Reading this value cannot
/// change a choice or introduce a claim into the student's situation card.
struct BuddyExchange: Equatable {
    let question: String
    let reply: String
    let lineToTry: String
}

extension DemoSession {
    var buddyExchange: BuddyExchange {
        switch chapter {
        case .encounter:
            switch inspectedPaper {
            case .kit:
                BuddyExchange(question: "Did I send away the one thing I needed?",
                              reply: "You sent the kit yesterday. Remember the little slip they gave you on the way out? Let’s look for that.",
                              lineToTry: CounterPaper.receipt.question)
            case .permit:
                BuddyExchange(question: "They asked for the card. I’m still waiting for it.",
                              reply: "I heard that too. Tell them what happened yesterday, then ask what they can use while you wait.",
                              lineToTry: "What can I show you while I wait for my permit?")
            case .receipt:
                BuddyExchange(question: "I found the receipt. Will they take it?",
                              reply: "It shows you applied. Only the office can say what they’ll accept for this visit. Let’s check before we leave.",
                              lineToTry: "Can I use the postal receipt for this request?")
            default:
                BuddyExchange(question: "Giulia, what if I’ve brought the wrong paper?",
                              reply: "We can ask together. Think back to the post office yesterday. What did you walk out with?",
                              lineToTry: "Could you show me which document you mean?")
            }
        case .explain:
            switch permitAnswer {
            case .receiptAway:
                BuddyExchange(question: "I left the receipt at home. Have I ruined this?",
                              reply: "Take a breath. You still applied yesterday. The only thing that changed is what’s in your bag.",
                              lineToTry: "I applied, but my receipt is at home. What should I do next?")
            case .appliedWithReceipt:
                BuddyExchange(question: "What if I forget how to explain it?",
                              reply: "Let’s start with two things we know. You applied, and you have the receipt with you. Try moving it out of the bag.",
                              lineToTry: "I’ve applied. Would you like to see my postal receipt?")
            case .hasPermit, .notApplied, .notSure, nil:
                BuddyExchange(question: "How do I explain a different situation?",
                              reply: "Only keep the sentences you’re sure of. You can always ask the person at the desk to go through the rest with you.",
                              lineToTry: "Could we check what I need for my situation?")
            }
        case .rehearse:
            BuddyExchange(question: "Everyone behind me is waiting. Can I ask again?",
                          reply: "Of course. My first week here I took the wrong tram twice because I was too shy to ask. I’ll wait with you.",
                          lineToTry: "Could you say that more slowly, please?")
        case .check:
            if practice.result?.packingNote != nil {
                BuddyExchange(question: "Did we hear the same thing?",
                              reply: "Yes, both versions this time. That was our practice round. At a real desk, read the request back and wait for an answer.",
                              lineToTry: "Just to check, should I bring my passport and a copy?")
            } else {
                BuddyExchange(question: "We both heard passport. What did I miss?",
                              reply: "Listen for the little word “and”. I’m playing the clerk here, and I asked for two things. Try choosing both.",
                              lineToTry: "Do you need the original, a copy, or both?")
            }
        case .close:
            BuddyExchange(question: "What if I get stuck again tomorrow?",
                          reply: "Bring one question to the university desk. And if you’d like company, ask a classmate to practise with you. That’s how we met.",
                          lineToTry: "Could you help me practise what to say at the office?")
        }
    }
}
