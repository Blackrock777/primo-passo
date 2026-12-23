/// The help directory and Giulia share a single Apple Foundation Models schema.
enum WorryTopic: String, CaseIterable, Sendable {
    case firstTaxCode = "first-tax-code"
    case permitKit = "permit-kit"
    case fingerprinting = "fingerprinting"
    case health, housing, community
    case missingDocument = "missing-document"
    case noneOfThese = "none"
}

struct OnDeviceWorryClassifier: WorryClassifier {
    private let language = AppleGiuliaLanguage()

    func availability() async -> ClassifierAvailability {
        await language.availability()
    }

    func classify(_ worry: String, topics: [HelpTopic]) async throws -> String? {
        let interpretation = try await language.interpret(worry, previous: nil)
        let topic = GiuliaRules(worry, previous: nil).resolve(interpretation).subject.topic
        return topics.first { $0.id == topic.rawValue }?.id
    }
}
