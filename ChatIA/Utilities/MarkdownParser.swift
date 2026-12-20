import Foundation

struct MarkdownListItem: Equatable, Hashable {
    let text: String
    let indent: Int
    let isChecked: Bool?
}

enum MarkdownBlock: Equatable, Identifiable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case code(language: String?, code: String)
    case list(items: [MarkdownListItem], ordered: Bool)
    case table(headers: [String], rows: [[String]])
    case quote(String)
    case thematicBreak

    var id: String {
        switch self {
        case .heading(let level, let text):
            return "h\(level)-\(text)"
        case .paragraph(let text):
            return "p-\(text)"
        case .code(let language, let code):
            return "c-\(language ?? "")-\(code)"
        case .list(let items, let ordered):
            return "l-\(ordered)-\(items.map(\.text).joined(separator: "|"))"
        case .table(let headers, let rows):
            return "t-\(headers.joined(separator: "|"))-\(rows.count)"
        case .quote(let text):
            return "q-\(text)"
        case .thematicBreak:
            return "hr"
        }
    }
}

enum MarkdownParser {
    static func parse(_ source: String) -> [MarkdownBlock] {
        let normalized = source.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var index = 0
        var paragraph: [String] = []

        func flushParagraph() {
            let text = paragraph.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                blocks.append(.paragraph(text))
            }
            paragraph.removeAll()
        }

        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if let fence = codeFence(trimmed) {
                flushParagraph()
                let language = String(trimmed.dropFirst(fence.count)).trimmingCharacters(in: .whitespaces)
                index += 1
                var codeLines: [String] = []
                while index < lines.count {
                    let codeLine = lines[index]
                    let codeTrimmed = codeLine.trimmingCharacters(in: .whitespaces)
                    if codeTrimmed.hasPrefix(fence) && codeTrimmed.dropFirst(fence.count).trimmingCharacters(in: .whitespaces).isEmpty {
                        break
                    }
                    codeLines.append(codeLine)
                    index += 1
                }
                blocks.append(.code(language: language.isEmpty ? nil : language, code: codeLines.joined(separator: "\n")))
                if index < lines.count { index += 1 }
                continue
            }

            if trimmed.isEmpty {
                flushParagraph()
                index += 1
                continue
            }

            if isThematicBreak(trimmed) {
                flushParagraph()
                blocks.append(.thematicBreak)
                index += 1
                continue
            }

            if let heading = parseHeading(trimmed) {
                flushParagraph()
                blocks.append(heading)
                index += 1
                continue
            }

            if index + 1 < lines.count,
               let headers = parseTableRow(trimmed),
               isTableSeparator(lines[index + 1].trimmingCharacters(in: .whitespaces), expectedColumns: headers.count) {
                flushParagraph()
                index += 2
                var rows: [[String]] = []
                while index < lines.count {
                    let rowTrimmed = lines[index].trimmingCharacters(in: .whitespaces)
                    guard !rowTrimmed.isEmpty, let cells = parseTableRow(rowTrimmed) else { break }
                    var padded = cells
                    while padded.count < headers.count { padded.append("") }
                    rows.append(Array(padded.prefix(headers.count)))
                    index += 1
                }
                blocks.append(.table(headers: headers, rows: rows))
                continue
            }

            if trimmed.hasPrefix(">") && (trimmed.count == 1 || trimmed.dropFirst().first == " ") {
                flushParagraph()
                var quoteLines: [String] = []
                while index < lines.count {
                    let quoteTrimmed = lines[index].trimmingCharacters(in: .whitespaces)
                    if quoteTrimmed.hasPrefix("> ") {
                        quoteLines.append(String(quoteTrimmed.dropFirst(2)))
                    } else if quoteTrimmed == ">" {
                        quoteLines.append("")
                    } else {
                        break
                    }
                    index += 1
                }
                blocks.append(.quote(quoteLines.joined(separator: "\n")))
                continue
            }

            if let unordered = parseUnorderedItem(line) {
                flushParagraph()
                var items = [unordered]
                index += 1
                while index < lines.count, let item = parseUnorderedItem(lines[index]) {
                    items.append(item)
                    index += 1
                }
                blocks.append(.list(items: items, ordered: false))
                continue
            }

            if let ordered = parseOrderedItem(line) {
                flushParagraph()
                var items = [ordered]
                index += 1
                while index < lines.count, let item = parseOrderedItem(lines[index]) {
                    items.append(item)
                    index += 1
                }
                blocks.append(.list(items: items, ordered: true))
                continue
            }

            paragraph.append(line)
            index += 1
        }

        flushParagraph()
        return blocks
    }

    private static func codeFence(_ trimmed: String) -> String? {
        if trimmed.hasPrefix("```") { return "```" }
        if trimmed.hasPrefix("~~~") { return "~~~" }
        return nil
    }

    private static func isThematicBreak(_ trimmed: String) -> Bool {
        let stripped = trimmed.replacingOccurrences(of: " ", with: "")
        guard stripped.count >= 3 else { return false }
        return stripped.allSatisfy({ $0 == "-" }) || stripped.allSatisfy({ $0 == "*" }) || stripped.allSatisfy({ $0 == "_" })
    }

    private static func parseHeading(_ line: String) -> MarkdownBlock? {
        guard line.hasPrefix("#") else { return nil }
        var level = 0
        for character in line {
            if character == "#" { level += 1 } else { break }
        }
        guard (1...6).contains(level) else { return nil }
        let remainder = line.dropFirst(level)
        guard remainder.first == " " else { return nil }
        var text = remainder.trimmingCharacters(in: .whitespaces)
        while text.hasSuffix("#") {
            text.removeLast()
        }
        text = text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        return .heading(level: level, text: text)
    }

    private static func leadingIndentLevel(_ line: String) -> Int {
        var spaces = 0
        for ch in line {
            if ch == " " { spaces += 1 }
            else if ch == "\t" { spaces += 2 }
            else { break }
        }
        return min(spaces / 2, 3)
    }

    private static func parseUnorderedItem(_ line: String) -> MarkdownListItem? {
        let indent = leadingIndentLevel(line)
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let prefixLength: Int
        if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") || trimmed.hasPrefix("• ") {
            prefixLength = 2
        } else {
            return nil
        }
        let body = String(trimmed.dropFirst(prefixLength))
        if body.hasPrefix("[ ] ") {
            return MarkdownListItem(text: String(body.dropFirst(4)), indent: indent, isChecked: false)
        }
        if body.hasPrefix("[x] ") || body.hasPrefix("[X] ") {
            return MarkdownListItem(text: String(body.dropFirst(4)), indent: indent, isChecked: true)
        }
        return MarkdownListItem(text: body, indent: indent, isChecked: nil)
    }

    private static func parseOrderedItem(_ line: String) -> MarkdownListItem? {
        let indent = leadingIndentLevel(line)
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let sepIndex = trimmed.firstIndex(where: { $0 == "." || $0 == ")" }) else { return nil }
        let number = trimmed[..<sepIndex]
        guard !number.isEmpty, number.allSatisfy(\.isNumber) else { return nil }
        let after = trimmed[trimmed.index(after: sepIndex)...]
        guard after.first == " " else { return nil }
        return MarkdownListItem(text: String(after.dropFirst()), indent: indent, isChecked: nil)
    }

    private static func parseTableRow(_ trimmed: String) -> [String]? {
        guard trimmed.contains("|") else { return nil }
        var work = trimmed
        if work.hasPrefix("|") { work.removeFirst() }
        if work.hasSuffix("|") { work.removeLast() }
        let cells = work.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        guard cells.count >= 2 else { return nil }
        return cells
    }

    private static func isTableSeparator(_ trimmed: String, expectedColumns: Int) -> Bool {
        guard let cells = parseTableRow(trimmed), cells.count == expectedColumns else { return false }
        return cells.allSatisfy { cell in
            let cleaned = cell.replacingOccurrences(of: ":", with: "").replacingOccurrences(of: "-", with: "").trimmingCharacters(in: .whitespaces)
            return cleaned.isEmpty && cell.contains("-")
        }
    }
}
