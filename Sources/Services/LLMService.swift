import Foundation

actor LLMService {
    static let shared = LLMService()

    private var currentProvider: LLMProvider?

    private init() {}

    func setProvider(_ provider: LLMProvider) {
        self.currentProvider = provider
    }

    func getProvider() -> LLMProvider? {
        return currentProvider
    }

    func chat(messages: [ChatMessage]) async throws -> String {
        guard let provider = currentProvider else {
            throw LLMError.noProviderConfigured
        }

        let url: URL
        let body: Data
        let headers: [String: String]

        switch provider.providerType {
        case .openai, .ollama, .custom:
            url = URL(string: "\(provider.baseUrl)/chat/completions")!
            let requestBody = OpenAIRequest(
                model: provider.model,
                messages: messages.map { OpenAIMessage(role: $0.role, content: $0.content) }
            )
            body = try JSONEncoder().encode(requestBody)
            headers = [
                "Content-Type": "application/json",
                "Authorization": "Bearer \(provider.apiKey)"
            ]

        case .anthropic:
            url = URL(string: "\(provider.baseUrl)/messages")!

            // 分离 system 消息和普通消息
            let systemContent = messages.first { $0.role == "system" }?.content ?? ""
            let nonSystemMessages = messages.filter { $0.role != "system" }

            // 确保最后一条消息是 user
            var anthropicMessages = nonSystemMessages.map { AnthropicMessage(role: $0.role == "user" ? "user" : "assistant", content: $0.content) }
            if let lastMsg = anthropicMessages.last, lastMsg.role == "assistant" {
                anthropicMessages.append(AnthropicMessage(role: "user", content: "继续"))
            }

            let requestBody = AnthropicRequest(
                model: provider.model,
                system: systemContent,
                messages: anthropicMessages,
                max_tokens: 1024
            )
            body = try JSONEncoder().encode(requestBody)
            headers = [
                "Content-Type": "application/json",
                "x-api-key": provider.apiKey,
                "anthropic-version": "2023-06-01"
            ]
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw LLMError.apiError(statusCode: httpResponse.statusCode, message: errorMessage)
        }

        switch provider.providerType {
        case .openai, .ollama, .custom:
            let openAIResponse = try JSONDecoder().decode(OpenAIResponse.self, from: data)
            return openAIResponse.choices.first?.message.content ?? ""

        case .anthropic:
            let anthropicResponse = try JSONDecoder().decode(AnthropicResponse.self, from: data)
            return anthropicResponse.content.first?.text ?? ""
        }
    }

    // MARK: - SQL 分析相关方法

    func optimizeSQL(_ sql: String, context: String? = nil) async throws -> String {
        let systemPrompt = """
        你是一个 SQL 优化专家。请分析并优化以下 SQL 查询。
        只返回优化后的 SQL，不要解释。
        优化建议包括：
        - 添加合适的索引
        - 优化 WHERE 条件
        - 减少不必要的子查询
        - 优化 JOIN 顺序
        """

        let userMessage: String
        if let context = context {
            userMessage = "数据库上下文：\(context)\n\nSQL：\n\(sql)"
        } else {
            userMessage = "SQL：\n\(sql)"
        }

        let messages = [
            ChatMessage(role: "system", content: systemPrompt),
            ChatMessage(role: "user", content: userMessage)
        ]

        return try await chat(messages: messages)
    }

    func explainQuery(_ sql: String) async throws -> String {
        let systemPrompt = """
        你是一个 SQL 专家。请解释以下 SQL 查询的执行逻辑。
        用中文简洁回答，只解释关键部分。
        """

        let messages = [
            ChatMessage(role: "system", content: systemPrompt),
            ChatMessage(role: "user", content: "SQL：\n\(sql)")
        ]

        return try await chat(messages: messages)
    }
}

// MARK: - Request/Response Models

struct ChatMessage: Codable {
    let role: String
    let content: String
}

struct OpenAIRequest: Codable {
    let model: String
    let messages: [OpenAIMessage]
}

struct OpenAIMessage: Codable {
    let role: String
    let content: String
}

struct OpenAIResponse: Codable {
    let choices: [OpenAIChoice]
}

struct OpenAIChoice: Codable {
    let message: OpenAIMessage
}

struct AnthropicRequest: Codable {
    let model: String
    let system: String
    let messages: [AnthropicMessage]
    let max_tokens: Int
}

struct AnthropicMessage: Codable {
    let role: String
    let content: String
}

struct AnthropicResponse: Codable {
    let content: [AnthropicContent]
}

struct AnthropicContent: Codable {
    let type: String
    let text: String
}

// MARK: - Errors

enum LLMError: LocalizedError {
    case noProviderConfigured
    case invalidResponse
    case apiError(statusCode: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .noProviderConfigured:
            return "未配置 LLM Provider"
        case .invalidResponse:
            return "无效的响应"
        case .apiError(let statusCode, let message):
            return "API 错误 (\(statusCode)): \(message)"
        }
    }
}
