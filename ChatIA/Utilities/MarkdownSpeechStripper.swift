import Foundation

enum MarkdownSpeechStripper {
    static func strip(_ source: String) -> String {
        cleanForSpeech(source)
    }

    /// Removes <think> blocks, A2UI JSON/fenced blocks, code fences, and Markdown syntax for natural TTS.
    static func cleanForSpeech(_ source: String) -> String {
        var text = source.replacingOccurrences(of: "\r\n", with: "\n")
        // Strip <think>...</think> (closed or still-open while streaming)
        text = text.replacingOccurrences(of: "<think>[\\s\\S]*?</think>", with: " ", options: [.regularExpression, .caseInsensitive])
        text = text.replacingOccurrences(of: "<think>[\\s\\S]*$", with: " ", options: [.regularExpression, .caseInsensitive])
        // Strip fenced code / a2ui blocks
        text = text.replacingOccurrences(of: "```[\\s\\S]*?```", with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: "```[\\s\\S]*$", with: " ", options: .regularExpression)
        // Strip inline A2UI JSON objects if any leaked outside fences
        text = text.replacingOccurrences(of: "\\{[\\s\\S]*?\"surfaceUpdate\"[\\s\\S]*?\\}", with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\{[\\s\\S]*?\"createSurface\"[\\s\\S]*?\\}", with: " ", options: .regularExpression)
        // Strip inline markdown
        text = text.replacingOccurrences(of: "`([^`]+)`", with: "$1", options: .regularExpression)
        text = text.replacingOccurrences(of: "!\\[([^\\]]*)\\]\\([^)]+\\)", with: "$1", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\[([^\\]]+)\\]\\([^)]+\\)", with: "$1", options: .regularExpression)
        text = text.replacingOccurrences(of: "(?m)^#{1,6}\\s*", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "(?m)^>\\s?", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "(?m)^\\s*[-*+]\\s+", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "[*_~]{1,3}", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Splits a streaming text buffer on sentence boundaries (. ? ! \n) returning completed sentences and any incomplete remainder.
    static func splitIntoSentences(_ buffer: String) -> (sentences: [String], remainder: String) {
        var sentences: [String] = []
        var current = ""
        let chars = Array(buffer)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            current.append(ch)
            let isLineBreak = ch == "\n"
            let isTerminalPunct = ch == "." || ch == "?" || ch == "!"
            let nextIsBoundary: Bool = {
                if i + 1 >= chars.count { return false }
                let next = chars[i + 1]
                return next == " " || next == "\n" || next == "\t" || next == "\"" || next == "»" || next == ")"
            }()
            if isLineBreak || (isTerminalPunct && nextIsBoundary) {
                let cleaned = cleanForSpeech(current)
                if !cleaned.isEmpty {
                    sentences.append(cleaned)
                }
                current = ""
            }
            i += 1
        }
        return (sentences, current)
    }
}
