import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

#if !os(Linux)
struct OpenAIClient: Sendable {
    var session: URLSession

    init(session: URLSession = SecureNetworkSession.shared) {
        self.session = session
    }

    func listModels(baseURL: String, apiKey: String, extraHeaders: [String: String] = [:]) async throws -> [String] {
        let url = try BaseURLNormalizer.endpoint(baseURL: baseURL, path: "models")
        try SecurityGuard.validateEndpointURL(url)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 30
        applyHeaders(to: &request, apiKey: apiKey, accept: "application/json", extraHeaders: extraHeaders)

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
            if decoded.ids.isEmpty {
                throw APIClientError.emptyModels
            }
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
        webSearch: WebSearchConfig = .disabled,
        extraHeaders: [String: String] = [:]
    ) -> AsyncThrowingStream<ChatStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.performStream(
                        baseURL: baseURL,
                        apiKey: apiKey,
                        model: model,
                        systemPrompt: systemPrompt,
                        temperature: temperature,
                        turns: turns,
                        webSearch: webSearch,
                        extraHeaders: extraHeaders,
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
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private struct AccumulatedToolCall {
        var id: String = ""
        var name: String = ""
        var arguments: String = ""
    }

    private func performStream(
        baseURL: String,
        apiKey: String,
        model: String,
        systemPrompt: String?,
        temperature: Double?,
        turns: [ChatTurn],
        webSearch: WebSearchConfig,
        extraHeaders: [String: String],
        continuation: AsyncThrowingStream<ChatStreamEvent, Error>.Continuation
    ) async throws {
        let url = try BaseURLNormalizer.endpoint(baseURL: baseURL, path: "chat/completions")
        try SecurityGuard.validateEndpointURL(url)
        var messages = ChatPayloadBuilder.buildMessages(systemPrompt: systemPrompt, turns: turns)
        var toolsEnabled = webSearch.enabled
        var includeUsage = true
        let maxToolRounds = 3
        let maxIterations = 8
        var completedRounds = 0
        var toolRoundsExecuted = 0
        var seenURLs = Set<String>()

        for round in 0..<maxIterations {
            try Task.checkCancellation()
            let tools = toolsEnabled ? OpenAIToolDefinition.webTools : nil
            let toolChoice = toolsEnabled ? "auto" : nil

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 180
            applyHeaders(to: &request, apiKey: apiKey, accept: "text/event-stream", extraHeaders: extraHeaders)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try ChatPayloadBuilder.encodeRequest(
                model: model,
                messages: messages,
                temperature: temperature,
                stream: true,
                includeUsage: includeUsage,
                tools: tools,
                toolChoice: toolChoice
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
                if completedRounds == 0 && (http.statusCode == 400 || http.statusCode == 422) {
                    if includeUsage {
                        includeUsage = false
                        continue
                    }
                    if toolsEnabled {
                        // Graceful fallback when a provider/model does not support tool calling
                        toolsEnabled = false
                        continue
                    }
                }
                throw APIClientError.fromHTTPStatus(http.statusCode, body: body)
            }
            completedRounds += 1

            var parser = SSEParser()
            var lineBytes = Data()
            var roundText = ""
            var toolCallsByIndex: [Int: AccumulatedToolCall] = [:]

            for try await byte in bytes {
                try Task.checkCancellation()
                lineBytes.append(byte)
                if byte == UInt8(ascii: "\n") {
                    let finished = try emit(
                        events: parser.append(lineBytes),
                        roundText: &roundText,
                        toolCallsByIndex: &toolCallsByIndex,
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
                    toolCallsByIndex: &toolCallsByIndex,
                    continuation: continuation
                )
            }
            _ = try emit(
                events: parser.finish(),
                roundText: &roundText,
                toolCallsByIndex: &toolCallsByIndex,
                continuation: continuation
            )

            if toolCallsByIndex.isEmpty || !toolsEnabled {
                continuation.yield(.toolStatus(nil))
                return
            }

            let sortedKeys = toolCallsByIndex.keys.sorted()
            var finalizedCalls: [OpenAIAssistantToolCall] = []
            for key in sortedKeys {
                guard let acc = toolCallsByIndex[key], !acc.name.isEmpty else { continue }
                let callID = acc.id.isEmpty ? "call_\(round)_\(key)" : acc.id
                let args = acc.arguments.trimmingCharacters(in: .whitespacesAndNewlines)
                finalizedCalls.append(
                    OpenAIAssistantToolCall(
                        id: callID,
                        type: "function",
                        function: .init(name: acc.name, arguments: args.isEmpty ? "{}" : args)
                    )
                )
            }

            if finalizedCalls.isEmpty {
                continuation.yield(.toolStatus(nil))
                return
            }

            if !roundText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                continuation.yield(.resetContent)
            }

            messages.append(
                APIMessage(
                    role: "assistant",
                    content: roundText.isEmpty ? nil : .text(roundText),
                    toolCalls: finalizedCalls
                )
            )

            for call in finalizedCalls {
                try Task.checkCancellation()
                let result = await WebSearchService.shared.executeTool(
                    name: call.function.name,
                    argumentsJSON: call.function.arguments,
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
                messages.append(
                    APIMessage(
                        role: "tool",
                        content: .text(result.output),
                        toolCallID: call.id,
                        name: call.function.name
                    )
                )
            }

            toolRoundsExecuted += 1
            if toolRoundsExecuted >= maxToolRounds {
                toolsEnabled = false
                messages.append(
                    APIMessage(
                        role: "user",
                        content: .text(WebSearchService.synthesisPrompt)
                    )
                )
                continuation.yield(.toolStatus("Redactando respuesta…"))
            } else {
                continuation.yield(.toolStatus(nil))
            }
        }
    }

    @discardableResult
    private func emit(
        events: [SSEEvent],
        roundText: inout String,
        toolCallsByIndex: inout [Int: AccumulatedToolCall],
        continuation: AsyncThrowingStream<ChatStreamEvent, Error>.Continuation
    ) throws -> Bool {
        for event in events {
            switch event {
            case .done:
                return true
            case .data(let payload):
                if let message = ChatStreamDecoder.streamErrorMessage(from: payload) {
                    throw APIClientError.streamFailed(message)
                }
                if let data = payload.data(using: .utf8),
                   let chunk = try? JSONDecoder().decode(ChatCompletionChunk.self, from: data),
                   let deltas = chunk.choices?.first?.delta?.toolCalls {
                    for delta in deltas {
                        let idx = delta.index ?? 0
                        var current = toolCallsByIndex[idx] ?? AccumulatedToolCall()
                        if let id = delta.id, !id.isEmpty { current.id = id }
                        if let name = delta.function?.name, !name.isEmpty { current.name += name }
                        if let args = delta.function?.arguments, !args.isEmpty { current.arguments += args }
                        toolCallsByIndex[idx] = current
                    }
                }
                for item in OpenAIReasoningDecoder.events(from: payload) {
                    if case .text(let delta) = item {
                        roundText += delta
                    }
                    continuation.yield(item)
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

    private func applyHeaders(
        to request: inout URLRequest,
        apiKey: String,
        accept: String,
        extraHeaders: [String: String]
    ) {
        request.setValue(accept, forHTTPHeaderField: "Accept")
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            request.setValue("Bearer \(trimmed)", forHTTPHeaderField: "Authorization")
        }
        for (key, value) in extraHeaders {
            request.setValue(value, forHTTPHeaderField: key)
        }
    }
}

struct ChatAPIClient: Sendable {
    var openAI = OpenAIClient()
    var anthropic = AnthropicClient()

    func listModels(profile: ProviderProfile, baseURL: String, apiKey: String) async throws -> [String] {
        switch profile.format {
        case .openAICompatible:
            return try await openAI.listModels(
                baseURL: baseURL,
                apiKey: apiKey,
                extraHeaders: extraHeaders(for: profile)
            )
        case .anthropicMessages:
            return try await anthropic.listModels(baseURL: baseURL, apiKey: apiKey)
        }
    }

    func streamChat(
        profile: ProviderProfile,
        baseURL: String,
        apiKey: String,
        model: String,
        systemPrompt: String?,
        temperature: Double?,
        turns: [ChatTurn],
        webSearch: WebSearchConfig = .disabled
    ) -> AsyncThrowingStream<ChatStreamEvent, Error> {
        switch profile.format {
        case .openAICompatible:
            return openAI.streamChat(
                baseURL: baseURL,
                apiKey: apiKey,
                model: model,
                systemPrompt: systemPrompt,
                temperature: temperature,
                turns: turns,
                webSearch: webSearch,
                extraHeaders: extraHeaders(for: profile)
            )
        case .anthropicMessages:
            return anthropic.streamChat(
                baseURL: baseURL,
                apiKey: apiKey,
                model: model,
                systemPrompt: systemPrompt,
                temperature: temperature,
                turns: turns,
                webSearch: webSearch
            )
        }
    }

    private func extraHeaders(for profile: ProviderProfile) -> [String: String] {
        if profile.defaultBaseURL.localizedCaseInsensitiveContains("openrouter.ai") {
            return [
                "HTTP-Referer": "https://686f6c61.dev",
                "X-Title": "NaN Chat"
            ]
        }
        return [:]
    }
}
#endif
