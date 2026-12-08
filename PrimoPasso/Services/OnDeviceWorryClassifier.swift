import Foundation
import FoundationModels

/// The topic set the on-device model may choose from. Each case maps to a bundled HelpTopic ID;
/// a unit test checks the mapping, so content and model stay in sync.
@Generable(description: "The help topic that best matches a newly arrived student's worry")
enum WorryTopic: String, CaseIterable {
    case firstTaxCode = "first-tax-code"
    case permitKit = "permit-kit"
    case fingerprinting = "fingerprinting"
    case health = "health"
    case housing = "housing"
    case community = "community"
    case missingDocument = "missing-document"
    case noneOfThese = "none"
}

@Generable
struct WorryClassification {
    @Guide(description: "The single best topic, or noneOfThese if no topic clearly fits")
    var topic: WorryTopic
}

/// Uses Apple's on-device SystemLanguageModel only — never Private Cloud Compute or a server.
/// It classifies; it never writes guidance, decides eligibility or calculates dates.
struct OnDeviceWorryClassifier: WorryClassifier {
    func availability() async -> ClassifierAvailability {
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            return model.supportsLocale(Locale(identifier: "en_GB")) ? .available : .unavailable("English is not supported by the on-device model here")
        case .unavailable(.deviceNotEligible): return .unavailable("This device does not support Apple Intelligence")
        case .unavailable(.appleIntelligenceNotEnabled): return .unavailable("Apple Intelligence is turned off")
        case .unavailable(.modelNotReady): return .unavailable("The on-device model is still downloading")
        case .unavailable: return .unavailable("The on-device model is unavailable")
        }
    }

    func classify(_ worry: String, topics: [HelpTopic]) async throws -> String? {
        // Only short topic summaries go into the context — never the whole guide.
        let menu = topics.map { "- \($0.id): \($0.title). \($0.summary)" }.joined(separator: "\n")
        let session = LanguageModelSession(instructions: """
            You sort a newly arrived international student's worry into one help topic for an app about first steps in Turin, Italy.
            Choose exactly one topic from this list, or noneOfThese if none clearly fits:
            \(menu)
            Do not answer the question. Do not give advice.
            """)
        let response = try await session.respond(to: "Student's worry: \(worry)",
                                                  generating: WorryClassification.self,
                                                  options: GenerationOptions(samplingMode: .greedy))
        let topic = response.content.topic
        return topic == .noneOfThese ? nil : topic.rawValue
    }
}
