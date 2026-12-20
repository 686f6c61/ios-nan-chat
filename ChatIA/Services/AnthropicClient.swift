import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct AnthropicToolDefinition: Encodable, Equatable, Sendable {
    let name: String
    let description: String
    let inputSchema: JSONValue

    enum CodingKeys: String, CodingKey {
        case name
        case description
        case inputSchema = "input_schema"
    }

    static let webTools: [AnthropicToolDefinition] = [
        AnthropicToolDefinition(
            name: "web_search",
            description: "Busca información actualizada en Internet y devuelve títulos, URLs y extractos.",
            inputSchema: .object([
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
        ),
        AnthropicToolDefinition(
            name: "fetch_url",
            description: "Descarga y extrae el texto limpio de una página web concreta.",
            inputSchema: .object([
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
    ]
}

struct AnthropicMessageRequest: Encodable, Equatable {
    let model: String
    let maxTokens: Int
    let stream: Bool
    let system: String?
    let temperature: Double?
    let messages: [AnthropicMessage]
    let tools: [AnthropicToolDefinition]?

    init(
        model: String,
        maxTokens: Int,
        stream: Bool,
        system: String?,
        temperature: Double?,
        messages: [AnthropicMessage],
        tools: [AnthropicToolDefinition]? = nil
    ) {
        self.model = model
        self.maxTokens = maxTokens
        self.stream = stream
        self.system = system
        self.temperature = temperature
        self.messages = messages
        self.tools = tools
    }

    enum CodingKeys: String, CodingKey {
        case model
        case maxTokens = "max_tokens"
        case stream
        case system
        case temperature
        case messages
        case tools
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(model, forKey: .model)
        try container.encode(maxTokens, forKey: .maxTokens)
        try container.encode(stream, forKey: .stream)
        try container.encodeIfPresent(system, forKey: .system)
        try container.encodeIfPresent(temperature, forKey: .temperature)
        try container.encode(messages, forKey: .messages)
        try container.encodeIfPresent(tools, forKey: .tools)
    }
}

struct AnthropicMessage: Encodable, Equatable {
    let role: String
    let content: AnthropicContent
}

enum AnthropicContent: Encodable, Equatable {
    case text(String)
    case parts([AnthropicContentPart])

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

struct AnthropicContentPart: Encodable, Equatable {
    let type: String
    let text: String?
    let source: AnthropicImageSource?
    let id: String?
    let name: String?
    let input: JSONValue?
    let toolUseID: String?
    let content: String?

    static func text(_ value: String) -> AnthropicContentPart {
        AnthropicContentPart(type: "text", text: value, source: nil, id: nil, name: nil, input: nil, toolUseID: nil, content: nil)
    }

    static func imageJPEGBase64(_ base64: String) -> AnthropicContentPart {
        AnthropicContentPart(
            type: "image",
            text: nil,
            source: AnthropicImageSource(type: "base64", mediaType: "image/jpeg", data: base64),
            id: nil,
            name: nil,
            input: nil,
            toolUseID: nil,
            content: nil
        )
    }

    static func toolUse(id: String, name: String, input: JSONValue) -> AnthropicContentPart {
        AnthropicContentPart(
            type: "tool_use",
            text: nil,
            source: nil,
            id: id,
            name: name,
            input: input,
            toolUseID: nil,
            content: nil
        )
    }

    static func toolResult(toolUseID: String, content: String) -> AnthropicContentPart {
        AnthropicContentPart(
            type: "tool_result",
            text: nil,
            source: nil,
            id: nil,
            name: nil,
            input: nil,
            toolUseID: toolUseID,
            content: content
        )
    }

    enum CodingKeys: String, CodingKey {
        case type, text, source, id, name, input, content
        case toolUseID = "tool_use_id"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(type, forKey: .type)
        try container.encodeIfPresent(text, forKey: .text)
        try container.encodeIfPresent(source, forKey: .source)
        try container.encodeIfPresent(id, forKey: .id)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(input, forKey: .input)
        try container.encodeIfPresent(toolUseID, forKey: .toolUseID)
        try container.encodeIfPresent(content, forKey: .content)
    }
}

struct AnthropicImageSource: Encodable, Equatable {
    let type: String
    let mediaType: String
    let data: String

    enum CodingKeys: String, CodingKey {
        case type
        case mediaType = "media_type"
        case data
    }
}

enum AnthropicPayloadBuilder {
    static let defaultMaxTokens = 8192
    static let apiVersion = "2023-06-01"

    static func buildMessages(from turns: [ChatTurn]) -> [AnthropicMessage] {
        turns.compactMap(message(from:))
    }

    static func makeRequest(
        model: String,
        systemPrompt: String?,
        temperature: Double?,
        stream: Bool,
        turns: [ChatTurn],
        tools: [AnthropicToolDefinition]? = nil
    ) -> AnthropicMessageRequest {
        makeRequest(
            model: model,
            systemPrompt: systemPrompt,
            temperature: temperature,
            stream: stream,
            messages: buildMessages(from: turns),
            tools: tools
        )
    }

    static func makeRequest(
        model: String,
        systemPrompt: String?,
        temperature: Double?,
        stream: Bool,
        messages: [AnthropicMessage],
        tools: [AnthropicToolDefinition]? = nil
    ) -> AnthropicMessageRequest {
        let system = systemPrompt?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTemperature: Double?
        if let temperature, ModelPresets.supportsTemperature(model) {
            resolvedTemperature = temperature
        } else {
            resolvedTemperature = nil
        }

        return AnthropicMessageRequest(
            model: model,
            maxTokens: defaultMaxTokens,
            stream: stream,
            system: (system?.isEmpty == false) ? system : nil,
            temperature: resolvedTemperature,
            messages: messages,
            tools: (tools?.isEmpty == false) ? tools : nil
        )
    }

    static func encodeRequest(
        model: String,
        systemPrompt: String?,
        temperature: Double?,
        stream: Bool,
        turns: [ChatTurn],
        tools: [AnthropicToolDefinition]? = nil
    ) throws -> Data {
        try encodeRequest(
            model: model,
            systemPrompt: systemPrompt,
            temperature: temperature,
            stream: stream,
            messages: buildMessages(from: turns),
            tools: tools
        )
    }

    static func encodeRequest(
        model: String,
        systemPrompt: String?,
        temperature: Double?,
        stream: Bool,
        messages: [AnthropicMessage],
        tools: [AnthropicToolDefinition]? = nil
    ) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(
            makeRequest(
                model: model,
                systemPrompt: systemPrompt,
                temperature: temperature,
                stream: stream,
                messages: messages,
                tools: tools
            )
        )
    }

    private static func message(from turn: ChatTurn) -> AnthropicMessage? {
        switch turn.role {
        case .system:
            return nil
        case .assistant:
            return AnthropicMessage(role: "assistant", content: .text(turn.text))
        case .user:
            let composed = turn.composedText
            if turn.imageJPEGBase64.isEmpty {
                return AnthropicMessage(role: "user", content: .text(composed))
            }
            var parts: [AnthropicContentPart] = []
            if !composed.isEmpty {
                parts.append(.text(composed))
            }
            for base64 in turn.imageJPEGBase64 where !base64.isEmpty {
                parts.append(.imageJPEGBase64(base64))
            }
            if parts.isEmpty {
                parts.append(.text(""))
            }
            return AnthropicMessage(role: "user", content: .parts(parts))
        }
    }
}

enum AnthropicStreamDecoder {
    struct Event: Decodable {
        struct ContentBlock: Decodable {
            let type: String?
            let id: String?
            let name: String?
        }

        struct Delta: Decodable {
            let type: String?
            let text: String?
            let thinking: String?
            let partialJSON: String?

            enum CodingKeys: String, CodingKey {
                case type, text, thinking
                case partialJSON = "partial_json"
            }
        }

        struct Usage: Decodable {
            let inputTokens: Int?
            let outputTokens: Int?

            enum CodingKeys: String, CodingKey {
                case inputTokens = "input_tokens"
                case outputTokens = "output_tokens"
            }
        }

        struct MessageEnvelope: Decodable {
            let usage: Usage?
        }

        struct StreamError: Decodable {
            let type: String?
            let message: String?
        }

        let type: String?
        let index: Int?
        let contentBlock: ContentBlock?
        let delta: Delta?
        let error: StreamError?
        let message: MessageEnvelope?
        let usage: Usage?

        enum CodingKeys: String, CodingKey {
            case type, index, delta, error, message, usage
            case contentBlock = "content_block"
        }
    }

    enum Outcome: Equatable {
        case events([ChatStreamEvent])
        case toolUseStart(index: Int, id: String, name: String)
        case toolUseInputDelta(index: Int, partialJSON: String)
        case stop
        case error(String)
        case ignore
    }

    static func decode(payload: String) -> Outcome {
        guard let data = payload.data(using: .utf8),
              let event = try? JSONDecoder().decode(Event.self, from: data) else {
            return .ignore
        }

        switch event.type {
        case "content_block_start":
            if event.contentBlock?.type == "tool_use",
               let id = event.contentBlock?.id,
               let name = event.contentBlock?.name {
                return .toolUseStart(index: event.index ?? 0, id: id, name: name)
            }
            return .ignore
        case "content_block_delta":
            if event.delta?.type == "input_json_delta", let partial = event.delta?.partialJSON, !partial.isEmpty {
                return .toolUseInputDelta(index: event.index ?? 0, partialJSON: partial)
            }
            if event.delta?.type == "thinking_delta", let thinking = event.delta?.thinking, !thinking.isEmpty {
                return .events([.reasoning(thinking)])
            }
            if event.delta?.type == "text_delta", let text = event.delta?.text, !text.isEmpty {
                return .events([.text(text)])
            }
            if let thinking = event.delta?.thinking, !thinking.isEmpty {
                return .events([.reasoning(thinking)])
            }
            if let text = event.delta?.text, !text.isEmpty {
                return .events([.text(text)])
            }
            return .ignore
        case "message_start":
            if let input = event.message?.usage?.inputTokens, input > 0 {
                return .events([.usage(TokenUsage(promptTokens: input, completionTokens: 0, isEstimated: false))])
            }
            return .ignore
        case "message_delta":
            if let output = event.usage?.outputTokens, output > 0 {
                return .events([.usage(TokenUsage(promptTokens: 0, completionTokens: output, isEstimated: false))])
            }
            return .ignore
        case "message_stop":
            return .stop
        case "error":
            let message = event.error?.message?.trimmingCharacters(in: .whitespacesAndNewlines)
            return .error((message?.isEmpty == false) ? message! : "El servicio de Anthropic devolvió un error.")
        default:
            return .ignore
        }
    }
}

#if !os(Linux)
struct AnthropicClient: Sendable {
    var session: URLSession

    init(session: URLSession = SecureNetworkSession.shared) {
        self.session = session
    }

    func listModels(baseURL: String, apiKey: String) async throws -> [String] {
        let url = try BaseURLNormalizer.endpoint(baseURL: baseURL, path: "models")
        try SecurityGuard.validateEndpointURL(url)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 30
        applyHeaders(to: &request, apiKey: apiKey, accept: "application/json")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw APIClientError.fromURLError(error)
        } catch is CancellationError {
            throw APIClientError.cancelled
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.decoding
        }
        guard (200...299).contains(http.statusCode) else {
            throw APIClientError.fromHTTPStatus(http.statusCode, body: data)
        }

        do {
            let decoded = try ModelsListResponse.decode(from: data)
            if decoded.ids.isEmpty { throw APIClientError.emptyModels }
            return decoded.ids
        } catch let error as APIClientError {
            throw error
        } catch {
            throw APIClientError.decoding
        }
    }

    func streamChat(
        baseURL: String,
        apiKey: String,
        model: String,
        systemPrompt: String?,
        temperature: Double?,
        turns: [ChatTurn],
        webSearch: WebSearchConfig = .disabled
    ) -> AsyncThrowingStream<ChatStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await performStream(
                        baseURL: baseURL,
                        apiKey: apiKey,
                        model: model,
                        systemPrompt: systemPrompt,
                        temperature: temperature,
                        turns: turns,
                        webSearch: webSearch,
                        continuation: continuation
                    )
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch let error as URLError where error.code == .cancelled {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private struct AccumulatedToolUse {
        var id: String
        var name: String
        var partialJSON: String = ""
    }

    private func performStream(
        baseURL: String,
        apiKey: String,
        model: String,
        systemPrompt: String?,
        temperature: Double?,
        turns: [ChatTurn],
        webSearch: WebSearchConfig,
        continuation: AsyncThrowingStream<ChatStreamEvent, Error>.Continuation
    ) async throws {
        let url = try BaseURLNormalizer.endpoint(baseURL: baseURL, path: "messages")
        try SecurityGuard.validateEndpointURL(url)
        var messages = AnthropicPayloadBuilder.buildMessages(from: turns)
        var toolsEnabled = webSearch.enabled
        let maxToolRounds = 3
        let maxIterations = 6
        var toolRoundsExecuted = 0
        var seenURLs = Set<String>()

        for round in 0..<maxIterations {
            try Task.checkCancellation()
            let tools = toolsEnabled ? AnthropicToolDefinition.webTools : nil

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 180
            applyHeaders(to: &request, apiKey: apiKey, accept: "text/event-stream")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try AnthropicPayloadBuilder.encodeRequest(
                model: model,
                systemPrompt: systemPrompt,
                temperature: temperature,
                stream: true,
                messages: messages,
                tools: tools
            )

            let bytes: URLSession.AsyncBytes
            let response: URLResponse
            do {
                (bytes, response) = try await session.bytes(for: request)
            } catch let error as URLError {
                throw APIClientError.fromURLError(error)
            }

            guard let http = response as? HTTPURLResponse else {
                throw APIClientError.decoding
            }
            if !(200...299).contains(http.statusCode) {
                let body = try await collectBody(from: bytes)
                if toolsEnabled && round == 0 && (http.statusCode == 400 || http.statusCode == 422) {
                    toolsEnabled = false
                    continue
                }
                throw APIClientError.fromHTTPStatus(http.statusCode, body: body)
            }

            var parser = SSEParser()
            var lineBytes = Data()
            var roundText = ""
            var toolUsesByIndex: [Int: AccumulatedToolUse] = [:]

            for try await byte in bytes {
                try Task.checkCancellation()
                lineBytes.append(byte)
                if byte == UInt8(ascii: "\n") {
                    let finished = try emit(
                        events: parser.append(lineBytes),
                        roundText: &roundText,
                        toolUsesByIndex: &toolUsesByIndex,
                        continuation: continuation
                    )
                    lineBytes.removeAll(keepingCapacity: true)
                    if finished { break }
                }
            }
            if !lineBytes.isEmpty {
                _ = try emit(
                    events: parser.append(lineBytes),
                    roundText: &roundText,
                    toolUsesByIndex: &toolUsesByIndex,
                    continuation: continuation
                )
            }
            _ = try emit(
                events: parser.finish(),
                roundText: &roundText,
                toolUsesByIndex: &toolUsesByIndex,
                continuation: continuation
            )

            if toolUsesByIndex.isEmpty || !toolsEnabled {
                continuation.yield(.toolStatus(nil))
                return
            }

            if !roundText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                continuation.yield(.resetContent)
            }

            let sortedKeys = toolUsesByIndex.keys.sorted()
            var assistantParts: [AnthropicContentPart] = []
            if !roundText.isEmpty {
                assistantParts.append(.text(roundText))
            }
            var toolUses: [AccumulatedToolUse] = []
            for key in sortedKeys {
                guard let item = toolUsesByIndex[key] else { continue }
                let rawArgs = item.partialJSON.trimmingCharacters(in: .whitespacesAndNewlines)
                let inputJSON = JSONValue.fromJSONString(rawArgs.isEmpty ? "{}" : rawArgs)
                assistantParts.append(.toolUse(id: item.id, name: item.name, input: inputJSON))
                toolUses.append(item)
            }

            messages.append(AnthropicMessage(role: "assistant", content: .parts(assistantParts)))

            var resultParts: [AnthropicContentPart] = []
            for item in toolUses {
                try Task.checkCancellation()
                let rawArgs = item.partialJSON.trimmingCharacters(in: .whitespacesAndNewlines)
                let result = await WebSearchService.shared.executeTool(
                    name: item.name,
                    argumentsJSON: rawArgs.isEmpty ? "{}" : rawArgs,
                    config: webSearch,
                    excludingURLs: seenURLs
                ) { status in
                    continuation.yield(.toolStatus(status))
                }
                for src in result.sources {
                    seenURLs.insert(src.url.lowercased())
                }
                if !result.sources.isEmpty {
                    continuation.yield(.webSources(result.sources))
                }
                resultParts.append(.toolResult(toolUseID: item.id, content: result.output))
            }

            toolRoundsExecuted += 1
            if toolRoundsExecuted >= maxToolRounds {
                toolsEnabled = false
                resultParts.append(.text(WebSearchService.synthesisPrompt))
                continuation.yield(.toolStatus("Redactando respuesta…"))
            } else {
                continuation.yield(.toolStatus(nil))
            }

            messages.append(AnthropicMessage(role: "user", content: .parts(resultParts)))
        }
    }

    private func emit(
        events: [SSEEvent],
        roundText: inout String,
        toolUsesByIndex: inout [Int: AccumulatedToolUse],
        continuation: AsyncThrowingStream<ChatStreamEvent, Error>.Continuation
    ) throws -> Bool {
        for event in events {
            switch event {
            case .done:
                return true
            case .data(let payload):
                switch AnthropicStreamDecoder.decode(payload: payload) {
                case .events(let items):
                    for item in items {
                        if case .text(let delta) = item {
                            roundText += delta
                        }
                        continuation.yield(item)
                    }
                case .toolUseStart(let index, let id, let name):
                    toolUsesByIndex[index] = AccumulatedToolUse(id: id, name: name)
                case .toolUseInputDelta(let index, let partial):
                    if var current = toolUsesByIndex[index] {
                        current.partialJSON += partial
                        toolUsesByIndex[index] = current
                    }
                case .stop:
                    return true
                case .error(let message):
                    throw APIClientError.streamFailed(message)
                case .ignore:
                    break
                }
            }
        }
        return false
    }

    private func collectBody(from bytes: URLSession.AsyncBytes) async throws -> Data {
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            if data.count >= 65_536 { break }
        }
        return data
    }

    private func applyHeaders(to request: inout URLRequest, apiKey: String, accept: String) {
        request.setValue(accept, forHTTPHeaderField: "Accept")
        request.setValue(AnthropicPayloadBuilder.apiVersion, forHTTPHeaderField: "anthropic-version")
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            request.setValue(trimmed, forHTTPHeaderField: "x-api-key")
        }
    }
}
#endif
