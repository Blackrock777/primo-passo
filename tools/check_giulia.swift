// Optional live smoke test for a Mac with the system language model installed.
// Run from the repository root. See docs/OFFLINE-CHAT.md.
import Foundation

@main
struct CheckGiulia {
    @MainActor static func main() async throws {
        let ai = AppleGiuliaLanguage()
        guard await ai.availability() == .available else {
            print("SKIP — English on-device model unavailable")
            return
        }
        let cases: [(String, GiuliaSubject?, GiuliaSubject, GiuliaRequest)] = [
            ("My landlord wants an official Italian tax ID. How do I ask for one?", nil, .taxCode, .practice),
            ("Who could help me with that?", .taxCode, .taxCode, .findPeople),
            ("The slip they handed me after I mailed my application has disappeared.", nil, .lostReceipt, .explain),
            ("I left the receipt in my apartment. How do I explain this?", nil, .receiptAtHome, .practice),
            ("I keep eating lunch by myself. Where could I meet people?", nil, .community, .findPeople),
            ("Do they need a photocopy or the real one?", .passport, .passport, .originalOrCopy),
            ("What is the capital of Australia?", .housing, .unrelated, .explain)
        ]
        var failures = 0
        for (text, previous, subject, request) in cases {
            let prediction: GiuliaPlan?
            do {
                prediction = try await ai.interpret(text, previous: previous)
            } catch {
                prediction = nil
                print("Model unavailable or declined this example. Testing the local fallback.")
            }
            let plan = GiuliaRules(text, previous: previous).resolve(prediction)
            print("Model", prediction?.subject.rawValue ?? "none", prediction?.request.rawValue ?? "none",
                  "→ app", plan.subject.rawValue, plan.request.rawValue)
            if plan.subject != subject || plan.request != request { failures += 1 }
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: "PrimoPasso/Resources/content-en.json"))
        let chat = GiuliaChat(guide: try ContentRepository.load(data: data))
        chat.send("I have nowhere to sleep next semester. How can I find a bedroom near campus?")
        while chat.pending != nil { try await Task.sleep(for: .milliseconds(50)) }
        let match = chat.turns.last
        print("Free text", match?.plan.subject.rawValue ?? "no result", String(describing: match?.method))
        if match?.method != .model || match?.plan.subject != .housing { failures += 1 }
        guard failures == 0 else {
            print("Unexpected results", failures)
            exit(1)
        }
        print("PASS — seven interpretation checks and one live chat turn")
    }
}
