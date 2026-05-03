import Foundation

struct LLMProvider: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var baseUrl: String
    var apiKey: String
    var model: String
    var providerType: ProviderType
    var createdAt: Date
    var updatedAt: Date

    enum ProviderType: String, Codable, CaseIterable {
        case openai = "OpenAI"
        case anthropic = "Anthropic"
        case ollama = "Ollama"
        case custom = "Custom"

        var defaultModel: String {
            switch self {
            case .openai: return "gpt-4o"
            case .anthropic: return "claude-sonnet-4-20250514"
            case .ollama: return "llama3"
            case .custom: return ""
            }
        }

        var apiType: String {
            switch self {
            case .openai, .ollama, .custom: return "openai"
            case .anthropic: return "anthropic"
            }
        }
    }

    init(
        id: String = UUID().uuidString,
        name: String,
        baseUrl: String,
        apiKey: String = "",
        model: String,
        providerType: ProviderType,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.baseUrl = baseUrl
        self.apiKey = apiKey
        self.model = model
        self.providerType = providerType
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var isValid: Bool {
        !name.isEmpty && !baseUrl.isEmpty && !model.isEmpty
    }
}

extension LLMProvider {
    static let sampleOpenAI = LLMProvider(
        name: "OpenAI",
        baseUrl: "https://api.openai.com/v1",
        apiKey: "",
        model: "gpt-4o",
        providerType: .openai
    )

    static let sampleAnthropic = LLMProvider(
        name: "Anthropic",
        baseUrl: "https://api.anthropic.com/v1",
        apiKey: "",
        model: "claude-sonnet-4-20250514",
        providerType: .anthropic
    )
}
