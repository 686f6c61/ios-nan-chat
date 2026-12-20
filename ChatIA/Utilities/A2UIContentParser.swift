import Foundation

enum A2UIMessageSegment: Equatable, Identifiable {
    case markdown(String)
    case a2ui(rawJSON: String, isComplete: Bool)

    var id: String {
        switch self {
        case .markdown(let text):
            return "md-\(text.hashValue)"
        case .a2ui(let rawJSON, let isComplete):
            return "a2ui-\(isComplete)-\(rawJSON.hashValue)"
        }
    }
}

enum A2UIContentParser {
    private static let a2uiMarkers = [
        "```a2ui",
        "```A2UI",
        "\"createSurface\"",
        "\"updateComponents\"",
        "\"updateDataModel\""
    ]

    static func mightContainA2UI(_ text: String) -> Bool {
        for marker in a2uiMarkers where text.contains(marker) {
            return true
        }
        return false
    }

    static func parse(_ text: String, isStreaming: Bool) -> [A2UIMessageSegment] {
        guard !text.isEmpty else { return [] }
        guard mightContainA2UI(text) else {
            return [.markdown(text)]
        }

        let lines = text.components(separatedBy: "\n")
        var segments: [A2UIMessageSegment] = []
        var markdownBuffer: [String] = []

        func flushMarkdown() {
            let joined = markdownBuffer.joined(separator: "\n").trimmingCharacters(in: .newlines)
            if !joined.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                segments.append(.markdown(joined))
            }
            markdownBuffer.removeAll(keepingCapacity: true)
        }

        var index = 0
        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces).lowercased()
                let isExplicitA2UI = lang == "a2ui"
                let isCandidateJSON = lang == "json" || lang.isEmpty

                if isExplicitA2UI || isCandidateJSON {
                    var blockLines: [String] = []
                    var closingIndex: Int?
                    var cursor = index + 1
                    while cursor < lines.count {
                        if lines[cursor].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                            closingIndex = cursor
                            break
                        }
                        blockLines.append(lines[cursor])
                        cursor += 1
                    }

                    let payload = blockLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                    let isClosed = closingIndex != nil

                    if isExplicitA2UI || (isClosed && looksLikeA2UIPayload(payload)) {
                        flushMarkdown()
                        segments.append(.a2ui(rawJSON: payload, isComplete: isClosed || !isStreaming))
                        index = (closingIndex ?? (lines.count - 1)) + 1
                        continue
                    }
                }
            }

            if trimmed.hasPrefix("{") || trimmed.hasPrefix("[") {
                let remaining = lines[index...].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if looksLikeA2UIPayload(remaining), let (jsonChunk, consumedLines) = extractTopLevelJSON(from: lines, start: index) {
                    flushMarkdown()
                    segments.append(.a2ui(rawJSON: jsonChunk, isComplete: true))
                    index += consumedLines
                    continue
                }
            }

            markdownBuffer.append(line)
            index += 1
        }

        flushMarkdown()
        return segments.isEmpty ? [.markdown(text)] : segments
    }

    static func looksLikeA2UIPayload(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("{") || trimmed.hasPrefix("[") else { return false }
        return trimmed.contains("\"createSurface\"")
            || trimmed.contains("\"updateComponents\"")
            || trimmed.contains("\"updateDataModel\"")
    }

    private static func extractTopLevelJSON(from lines: [String], start: Int) -> (String, Int)? {
        let firstTrimmed = lines[start].trimmingCharacters(in: .whitespaces)
        guard let openChar = firstTrimmed.first, openChar == "{" || openChar == "[" else { return nil }
        let closeChar: Character = openChar == "{" ? "}" : "]"

        var depth = 0
        var inString = false
        var escaped = false
        var collected: [String] = []

        for offset in 0..<(lines.count - start) {
            let line = lines[start + offset]
            collected.append(line)
            for ch in line {
                if escaped {
                    escaped = false
                    continue
                }
                if ch == "\\" && inString {
                    escaped = true
                    continue
                }
                if ch == "\"" {
                    inString.toggle()
                    continue
                }
                if !inString {
                    if ch == openChar { depth += 1 }
                    else if ch == closeChar {
                        depth -= 1
                        if depth == 0 {
                            let candidate = collected.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                            if let data = candidate.data(using: .utf8),
                               (try? JSONSerialization.jsonObject(with: data)) != nil,
                               looksLikeA2UIPayload(candidate) {
                                return (candidate, offset + 1)
                            }
                            return nil
                        }
                    }
                }
            }
        }
        return nil
    }
}
