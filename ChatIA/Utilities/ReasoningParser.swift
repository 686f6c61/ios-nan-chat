import Foundation

struct TokenUsage: Equatable, Sendable {
    var promptTokens: Int
    var completionTokens: Int
    var isEstimated: Bool

    init(promptTokens: Int, completionTokens: Int, isEstimated: Bool = false) {
        self.promptTokens = max(0, promptTokens)
        self.completionTokens = max(0, completionTokens)
        self.isEstimated = isEstimated
    }

    var totalTokens: Int {
        promptTokens + completionTokens
    }

    static func estimate(promptChars: Int, completionChars: Int) -> TokenUsage {
        TokenUsage(
            promptTokens: max(1, promptChars / 4),
            completionTokens: max(1, completionChars / 4),
            isEstimated: true
        )
    }
}

enum ChatStreamEvent: Equatable, Sendable {
    case text(String)
    case reasoning(String)
    case toolStatus(String?)
    case webSources([WebSource])
    case usage(TokenUsage)
    case resetContent
}

enum ThinkTagSplitter {
    struct Result: Equatable {
        var visible: String
        var reasoning: String
        var isInsideThink: Bool
    }

    static func split(_ raw: String) -> Result {
        var visible = ""
        var reasoning = ""
        var remaining = raw[...]
        var inside = false

        while !remaining.isEmpty {
            if inside {
                if let close = remaining.range(of: "</think>", options: .caseInsensitive) {
                    reasoning += remaining[..<close.lowerBound]
                    remaining = remaining[close.upperBound...]
                    inside = false
                } else {
                    reasoning += remaining
                    remaining = ""
                }
            } else if let open = remaining.range(of: "<think>", options: .caseInsensitive) {
                visible += remaining[..<open.lowerBound]
                remaining = remaining[open.upperBound...]
                inside = true
            } else {
                visible += remaining
                remaining = ""
            }
        }

        return Result(
            visible: visible,
            reasoning: reasoning.trimmingCharacters(in: .whitespacesAndNewlines),
            isInsideThink: inside
        )
    }
}

enum OpenAIReasoningDecoder {
    static func events(from payload: String) -> [ChatStreamEvent] {
        guard let data = payload.data(using: .utf8) else { return [] }
        guard let chunk = try? JSONDecoder().decode(ChatCompletionChunk.self, from: data) else {
            return []
        }
        var events: [ChatStreamEvent] = []
        let delta = chunk.choices?.first?.delta
        if let reasoning = firstNonEmpty(delta?.reasoningContent, delta?.reasoning) {
            events.append(.reasoning(reasoning))
        }
        if let text = delta?.content, !text.isEmpty {
            events.append(.text(text))
        }
        if let usage = chunk.usage {
            let prompt = usage.promptTokens ?? 0
            let completion = usage.completionTokens ?? 0
            if prompt > 0 || completion > 0 {
                events.append(.usage(TokenUsage(promptTokens: prompt, completionTokens: completion, isEstimated: false)))
            }
        }
        return events
    }

    private static func firstNonEmpty(_ values: String?...) -> String? {
        for value in values {
            if let value, !value.isEmpty { return value }
        }
        return nil
    }
}
