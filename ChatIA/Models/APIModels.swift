import Foundation

struct ChatCompletionChunk: Decodable, Equatable {
    struct Choice: Decodable, Equatable {
        struct ToolCallDelta: Decodable, Equatable {
            struct FunctionDelta: Decodable, Equatable {
                let name: String?
                let arguments: String?
            }
            let index: Int?
            let id: String?
            let type: String?
            let function: FunctionDelta?
        }

        struct Delta: Decodable, Equatable {
            let role: String?
            let content: String?
            let reasoningContent: String?
            let reasoning: String?
            let toolCalls: [ToolCallDelta]?

            enum CodingKeys: String, CodingKey {
                case role
                case content
                case reasoningContent = "reasoning_content"
                case reasoning
                case toolCalls = "tool_calls"
            }
        }

        let delta: Delta?
        let finishReason: String?

        enum CodingKeys: String, CodingKey {
            case delta
            case finishReason = "finish_reason"
        }
    }

    struct StreamError: Decodable, Equatable {
        let message: String?
        let type: String?
        let code: String?
    }

    struct Usage: Decodable, Equatable {
        let promptTokens: Int?
        let completionTokens: Int?
        let totalTokens: Int?

        enum CodingKeys: String, CodingKey {
            case promptTokens = "prompt_tokens"
            case completionTokens = "completion_tokens"
            case totalTokens = "total_tokens"
        }
    }

    let choices: [Choice]?
    let error: StreamError?
    let usage: Usage?
}

struct ChatCompletionRequestBody: Encodable, Equatable {
    struct StreamOptions: Encodable, Equatable {
        let includeUsage: Bool

        enum CodingKeys: String, CodingKey {
            case includeUsage = "include_usage"
        }
    }

    let model: String
    let messages: [APIMessage]
    let temperature: Double?
    let stream: Bool
    let streamOptions: StreamOptions?
    let tools: [OpenAIToolDefinition]?
    let toolChoice: String?

    init(
        model: String,
        messages: [APIMessage],
        temperature: Double?,
        stream: Bool,
        streamOptions: StreamOptions? = nil,
        tools: [OpenAIToolDefinition]? = nil,
        toolChoice: String? = nil
    ) {
        self.model = model
        self.messages = messages
        self.temperature = temperature
        self.stream = stream
        self.streamOptions = streamOptions
        self.tools = tools
        self.toolChoice = toolChoice
    }

    enum CodingKeys: String, CodingKey {
        case model, messages, temperature, stream, tools
        case streamOptions = "stream_options"
        case toolChoice = "tool_choice"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(model, forKey: .model)
        try container.encode(messages, forKey: .messages)
        try container.encodeIfPresent(temperature, forKey: .temperature)
        try container.encode(stream, forKey: .stream)
        try container.encodeIfPresent(streamOptions, forKey: .streamOptions)
        try container.encodeIfPresent(tools, forKey: .tools)
        try container.encodeIfPresent(toolChoice, forKey: .toolChoice)
    }
}

struct APIMessage: Encodable, Equatable {
    let role: String
    let content: APIMessageContent?
    let toolCalls: [OpenAIAssistantToolCall]?
    let toolCallID: String?
    let name: String?

    init(
        role: String,
        content: APIMessageContent?,
        toolCalls: [OpenAIAssistantToolCall]? = nil,
        toolCallID: String? = nil,
        name: String? = nil
    ) {
        self.role = role
        self.content = content
        self.toolCalls = toolCalls
        self.toolCallID = toolCallID
        self.name = name
    }

    enum CodingKeys: String, CodingKey {
        case role, content, name
        case toolCalls = "tool_calls"
        case toolCallID = "tool_call_id"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(role, forKey: .role)
        if let content {
            try container.encode(content, forKey: .content)
        } else {
            try container.encodeNil(forKey: .content)
        }
        try container.encodeIfPresent(toolCalls, forKey: .toolCalls)
        try container.encodeIfPresent(toolCallID, forKey: .toolCallID)
        try container.encodeIfPresent(name, forKey: .name)
    }
}

enum APIMessageContent: Encodable, Equatable {
    case text(String)
    case parts([APIContentPart])

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .text(let value):
            try container.encode(value)
        case .parts(let parts):
            try container.encode(parts)
        }
    }
}

struct APIContentPart: Encodable, Equatable {
    let type: String
    let text: String?
    let imageURL: ImageURLPayload?

    enum CodingKeys: String, CodingKey {
        case type
        case text
        case imageURL = "image_url"
    }

    static func text(_ value: String) -> APIContentPart {
        APIContentPart(type: "text", text: value, imageURL: nil)
    }

    static func imageJPEGBase64(_ base64: String) -> APIContentPart {
        APIContentPart(
            type: "image_url",
            text: nil,
            imageURL: ImageURLPayload(url: "data:image/jpeg;base64,\(base64)")
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(type, forKey: .type)
        try container.encodeIfPresent(text, forKey: .text)
        try container.encodeIfPresent(imageURL, forKey: .imageURL)
    }
}

struct ImageURLPayload: Encodable, Equatable {
    let url: String
}

struct APIErrorEnvelope: Decodable {
    struct Detail: Decodable {
        let message: String?
        let type: String?
        let code: String?
    }

    let error: Detail?
    let message: String?
}

/// Decodifica `GET /models` con tolerancia a variantes habituales de APIs compatibles.
struct ModelsListResponse: Equatable {
    let ids: [String]

    static func decode(from data: Data) throws -> ModelsListResponse {
        let decoder = JSONDecoder()
        if let envelope = try? decoder.decode(OpenAIModelsEnvelope.self, from: data) {
            let ids = envelope.data.compactMap(\.resolvedID).filter { !$0.isEmpty }
            if !ids.isEmpty {
                return ModelsListResponse(ids: uniquePreservingOrder(ids))
            }
        }
        if let envelope = try? decoder.decode(NamedModelsEnvelope.self, from: data) {
            let ids = envelope.models.compactMap(\.resolvedID).filter { !$0.isEmpty }
            if !ids.isEmpty {
                return ModelsListResponse(ids: uniquePreservingOrder(ids))
            }
        }
        if let items = try? decoder.decode([FlexibleModelItem].self, from: data) {
            let ids = items.compactMap(\.resolvedID).filter { !$0.isEmpty }
            if !ids.isEmpty {
                return ModelsListResponse(ids: uniquePreservingOrder(ids))
            }
        }
        throw ModelsDecodingError.unrecognizedFormat
    }

    private static func uniquePreservingOrder(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for id in ids where seen.insert(id).inserted {
            result.append(id)
        }
        return result
    }
}

enum ModelsDecodingError: Error, Equatable {
    case unrecognizedFormat
}

private struct OpenAIModelsEnvelope: Decodable {
    let data: [FlexibleModelItem]
}

private struct NamedModelsEnvelope: Decodable {
    let models: [FlexibleModelItem]
}

private struct FlexibleModelItem: Decodable {
    let id: String?
    let name: String?
    let model: String?

    var resolvedID: String? {
        let candidates = [id, name, model]
        return candidates.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
    }
}

struct ChatTurn: Equatable, Sendable {
    enum Role: String, Sendable {
        case system
        case user
        case assistant
    }

    var role: Role
    var text: String
    var imageJPEGBase64: [String]
    var documentBlocks: [String]

    init(
        role: Role,
        text: String,
        imageJPEGBase64: [String] = [],
        documentBlocks: [String] = []
    ) {
        self.role = role
        self.text = text
        self.imageJPEGBase64 = imageJPEGBase64
        self.documentBlocks = documentBlocks
    }

    var composedText: String {
        var parts: [String] = []
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            parts.append(trimmed)
        }
        parts.append(contentsOf: documentBlocks.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        return parts.joined(separator: "\n\n")
    }
}

// MARK: - JSONValue & Tool Calling Models

enum JSONValue: Codable, Equatable, Sendable {
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case array([JSONValue])
    case object([String: JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let b = try? container.decode(Bool.self) {
            self = .bool(b)
        } else if let i = try? container.decode(Int.self) {
            self = .int(i)
        } else if let d = try? container.decode(Double.self) {
            self = .double(d)
        } else if let s = try? container.decode(String.self) {
            self = .string(s)
        } else if let arr = try? container.decode([JSONValue].self) {
            self = .array(arr)
        } else if let obj = try? container.decode([String: JSONValue].self) {
            self = .object(obj)
        } else {
            self = .null
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let s): try container.encode(s)
        case .int(let i): try container.encode(i)
        case .double(let d): try container.encode(d)
        case .bool(let b): try container.encode(b)
        case .array(let a): try container.encode(a)
        case .object(let o): try container.encode(o)
        case .null: try container.encodeNil()
        }
    }

    static func fromJSONString(_ raw: String) -> JSONValue {
        guard let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(JSONValue.self, from: data) else {
            return .object([:])
        }
        return decoded
    }
}

struct OpenAIToolDefinition: Encodable, Equatable, Sendable {
    struct FunctionDef: Encodable, Equatable, Sendable {
        let name: String
        let description: String
        let parameters: JSONValue
    }

    let type: String
    let function: FunctionDef

    static let webTools: [OpenAIToolDefinition] = [
        OpenAIToolDefinition(
            type: "function",
            function: FunctionDef(
                name: "web_search",
                description: "Busca información actualizada en Internet y devuelve títulos, URLs y extractos.",
                parameters: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "query": .object([
                            "type": .string("string"),
                            "description": .string("Consulta de búsqueda breve y concreta.")
                        ]),
                        "max_results": .object([
                            "type": .string("integer"),
                            "description": .string("Número máximo de resultados (entre 1 y 20; si se omite se usa el máximo configurado por el usuario).")
                        ])
                    ]),
                    "required": .array([.string("query")])
                ])
            )
        ),
        OpenAIToolDefinition(
            type: "function",
            function: FunctionDef(
                name: "fetch_url",
                description: "Descarga y extrae el texto limpio de una página web concreta.",
                parameters: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "url": .object([
                            "type": .string("string"),
                            "description": .string("URL completa que empieza por http:// o https://.")
                        ])
                    ]),
                    "required": .array([.string("url")])
                ])
            )
        )
    ]
}

struct OpenAIAssistantToolCall: Codable, Equatable, Sendable {
    struct FunctionCall: Codable, Equatable, Sendable {
        let name: String
        let arguments: String
    }

    let id: String
    let type: String
    let function: FunctionCall
}
