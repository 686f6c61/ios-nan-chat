import SwiftUI
import UIKit

struct MarkdownMessageView: View {
    @Environment(\.chatFontScale) private var fontScale
    let text: String
    var isUser: Bool = false
    var onCopyCode: ((String) -> Void)?

    var body: some View {
        let blocks = MarkdownParser.parse(text)
        VStack(alignment: .leading, spacing: 10) {
            if blocks.isEmpty {
                inlineText(text)
                    .font(fontScale.bodyFont)
            } else {
                ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                    blockView(block)
                }
            }
        }
        .font(fontScale.bodyFont)
    }

    @ViewBuilder
    private func blockView(_ block: MarkdownBlock) -> some View {
        switch block {
        case .heading(let level, let text):
            inlineText(text)
                .font(headingFont(level))
                .fontWeight(.semibold)
                .padding(.top, level <= 2 ? 4 : 2)
        case .paragraph(let text):
            inlineText(text)
                .fixedSize(horizontal: false, vertical: true)
        case .code(let language, let code):
            CodeBlockView(language: language, code: code, onCopy: onCopyCode)
        case .list(let items, let ordered):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .top, spacing: 8) {
                        if let checked = item.isChecked {
                            Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                .font(.subheadline)
                                .foregroundStyle(checked ? (isUser ? .white : AppTheme.accent) : (isUser ? Color.white.opacity(0.8) : AppTheme.secondaryText))
                                .padding(.top, 2)
                        } else {
                            Text(ordered ? "\(index + 1)." : "•")
                                .font(.body.monospacedDigit())
                                .foregroundStyle(isUser ? Color.white.opacity(0.9) : AppTheme.secondaryText)
                        }
                        inlineText(item.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.leading, CGFloat(item.indent) * 16)
                }
            }
        case .table(let headers, let rows):
            MarkdownTableView(headers: headers, rows: rows, isUser: isUser, renderCell: inlineText)
        case .quote(let text):
            HStack(alignment: .top, spacing: 10) {
                Rectangle()
                    .fill(isUser ? Color.white.opacity(0.6) : AppTheme.accent.opacity(0.75))
                    .frame(width: 3)
                    .clipShape(Capsule())
                inlineText(text)
                    .italic()
                    .foregroundStyle(isUser ? Color.white.opacity(0.92) : AppTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 2)
        case .thematicBreak:
            Divider()
        }
    }

    private func inlineText(_ source: String) -> Text {
        Text(attributed(from: source))
    }

    private func attributed(from source: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            allowsExtendedAttributes: true,
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        if var parsed = try? AttributedString(markdown: source, options: options) {
            style(&parsed)
            return parsed
        }
        // Line-by-line fallback so one malformed line never breaks the entire block
        let lines = source.components(separatedBy: "\n")
        var combined = AttributedString()
        for (idx, line) in lines.enumerated() {
            if idx > 0 { combined.append(AttributedString("\n")) }
            if var parsedLine = try? AttributedString(markdown: line, options: options) {
                style(&parsedLine)
                combined.append(parsedLine)
            } else {
                var plain = AttributedString(line)
                if isUser { plain.foregroundColor = .white }
                combined.append(plain)
            }
        }
        return combined
    }

    private func style(_ attr: inout AttributedString) {
        if isUser {
            attr.foregroundColor = .white
        }
        for run in attr.runs {
            let range = run.range
            if let intent = run.inlinePresentationIntent, intent.contains(.code) {
                attr[range].font = .system(size: fontScale.codeSize, design: .monospaced)
                attr[range].backgroundColor = isUser ? Color.white.opacity(0.18) : AppTheme.codeBackground
            }
            if run.link != nil {
                attr[range].foregroundColor = isUser ? .white : AppTheme.accent
                attr[range].underlineStyle = .single
            }
        }
    }

    private func headingFont(_ level: Int) -> Font {
        fontScale.headingFont(level)
    }
}

private struct MarkdownTableView: View {
    let headers: [String]
    let rows: [[String]]
    let isUser: Bool
    let renderCell: (String) -> Text

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Array(headers.enumerated()), id: \.offset) { idx, header in
                        renderCell(header)
                            .font(.subheadline.weight(.semibold))
                            .frame(minWidth: 96, maxWidth: 220, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                        if idx < headers.count - 1 {
                            Divider()
                        }
                    }
                }
                .background(isUser ? Color.white.opacity(0.16) : AppTheme.hairline.opacity(0.35))

                Divider()

                ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                    HStack(spacing: 0) {
                        ForEach(Array(row.enumerated()), id: \.offset) { colIndex, cell in
                            renderCell(cell)
                                .font(.subheadline)
                                .frame(minWidth: 96, maxWidth: 220, alignment: .leading)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                            if colIndex < row.count - 1 {
                                Divider()
                            }
                        }
                    }
                    .background(rowIndex.isMultiple(of: 2) ? Color.clear : (isUser ? Color.white.opacity(0.06) : AppTheme.codeBackground.opacity(0.5)))

                    if rowIndex < rows.count - 1 {
                        Divider()
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isUser ? Color.white.opacity(0.28) : AppTheme.hairline, lineWidth: 1)
            )
        }
    }
}

struct CodeBlockView: View {
    let language: String?
    let code: String
    var onCopy: ((String) -> Void)?

    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language?.isEmpty == false ? language! : "código")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)
                    .textCase(.lowercase)
                Spacer()
                Button {
                    UIPasteboard.general.string = code
                    onCopy?(code)
                    copied = true
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                        copied = false
                    }
                } label: {
                    Label(copied ? "Copiado" : "Copiar", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(AppTheme.hairline.opacity(0.35))

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(AppTheme.primaryText)
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(AppTheme.codeBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AppTheme.hairline, lineWidth: 1)
        )
    }
}
