import Foundation

enum ChatPayloadBuilder {
    static func buildMessages(systemPrompt: String?, turns: [ChatTurn]) -> [APIMessage] {
        var messages: [APIMessage] = []
        let trimmedPrompt = systemPrompt?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedPrompt.isEmpty {
            messages.append(APIMessage(role: "system", content: .text(trimmedPrompt)))
        }

        for turn in turns {
            switch turn.role {
            case .system:
                let text = turn.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    messages.append(APIMessage(role: "system", content: .text(text)))
                }
            case .assistant:
                messages.append(APIMessage(role: "assistant", content: .text(turn.text)))
            case .user:
                messages.append(userMessage(from: turn))
            }
        }
        return messages
    }

    static func userMessage(from turn: ChatTurn) -> APIMessage {
        let composed = turn.composedText
        if turn.imageJPEGBase64.isEmpty {
            return APIMessage(role: "user", content: .text(composed))
        }

        var parts: [APIContentPart] = []
        if !composed.isEmpty {
            parts.append(.text(composed))
        }
        for base64 in turn.imageJPEGBase64 where !base64.isEmpty {
            parts.append(.imageJPEGBase64(base64))
        }
        if parts.isEmpty {
            parts.append(.text(""))
        }
        return APIMessage(role: "user", content: .parts(parts))
    }

    static func makeRequestBody(
        model: String,
        systemPrompt: String?,
        temperature: Double?,
        stream: Bool,
        turns: [ChatTurn],
        tools: [OpenAIToolDefinition]? = nil,
        toolChoice: String? = nil
    ) -> ChatCompletionRequestBody {
        makeRequestBody(
            model: model,
            messages: buildMessages(systemPrompt: systemPrompt, turns: turns),
            temperature: temperature,
            stream: stream,
            tools: tools,
            toolChoice: toolChoice
        )
    }

    static func makeRequestBody(
        model: String,
        messages: [APIMessage],
        temperature: Double?,
        stream: Bool,
        includeUsage: Bool = false,
        tools: [OpenAIToolDefinition]? = nil,
        toolChoice: String? = nil
    ) -> ChatCompletionRequestBody {
        let resolvedTemperature: Double?
        if let temperature, ModelPresets.supportsTemperature(model) {
            resolvedTemperature = temperature
        } else {
            resolvedTemperature = nil
        }

        return ChatCompletionRequestBody(
            model: model,
            messages: messages,
            temperature: resolvedTemperature,
            stream: stream,
            streamOptions: (stream && includeUsage) ? .init(includeUsage: true) : nil,
            tools: (tools?.isEmpty == false) ? tools : nil,
            toolChoice: (tools?.isEmpty == false) ? toolChoice : nil
        )
    }

    static func encodeRequest(
        model: String,
        systemPrompt: String?,
        temperature: Double?,
        stream: Bool,
        turns: [ChatTurn],
        tools: [OpenAIToolDefinition]? = nil,
        toolChoice: String? = nil
    ) throws -> Data {
        try encodeRequest(
            model: model,
            messages: buildMessages(systemPrompt: systemPrompt, turns: turns),
            temperature: temperature,
            stream: stream,
            tools: tools,
            toolChoice: toolChoice
        )
    }

    static func encodeRequest(
        model: String,
        messages: [APIMessage],
        temperature: Double?,
        stream: Bool,
        includeUsage: Bool = false,
        tools: [OpenAIToolDefinition]? = nil,
        toolChoice: String? = nil
    ) throws -> Data {
        let body = makeRequestBody(
            model: model,
            messages: messages,
            temperature: temperature,
            stream: stream,
            includeUsage: includeUsage,
            tools: tools,
            toolChoice: toolChoice
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(body)
    }
}

enum BaseURLNormalizer {
    static let defaultBaseURL = "https://api.openai.com/v1"

    static func normalize(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while value.hasSuffix("/") {
            value.removeLast()
        }
        return value
    }

    static func endpoint(baseURL: String, path: String) throws -> URL {
        let normalized = normalize(baseURL)
        guard !normalized.isEmpty, let base = URL(string: normalized), base.scheme != nil, base.host != nil else {
            throw APIClientError.invalidBaseURL
        }
        let trimmedPath = path.hasPrefix("/") ? String(path.dropFirst()) : path
        guard let url = URL(string: normalized + "/" + trimmedPath) else {
            throw APIClientError.invalidBaseURL
        }
        return url
    }
}
