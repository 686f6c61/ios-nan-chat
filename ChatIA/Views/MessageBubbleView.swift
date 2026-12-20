import SwiftUI
import UIKit

struct MessageBubbleView: View {
    let message: ChatMessage
    let isSpeaking: Bool
    let onCopy: () -> Void
    let onRegenerate: () -> Void
    let onEdit: () -> Void
    let onSpeak: () -> Void
    var onA2UIAction: ((String) -> Void)? = nil
    var onSaveToMemory: (() -> Void)? = nil
    var onBranch: (() -> Void)? = nil
    var toolStatus: String? = nil

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if message.role == .user { Spacer(minLength: 48) }

            VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 8) {
                if !message.orderedAttachments.isEmpty {
                    attachmentGrid
                }

                if !message.orderedDocuments.isEmpty {
                    documentChips
                }

                if message.role == .assistant, let reasoning = message.reasoningContent, !reasoning.isEmpty {
                    ReasoningCardView(
                        reasoning: reasoning,
                        isStreaming: message.isStreaming,
                        hasVisibleAnswer: !message.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
                }

                if !message.content.isEmpty || message.isStreaming || message.errorText != nil {
                    bubbleContent
                }

                if message.role == .assistant && !message.webSources.isEmpty {
                    webSourcesStrip(message.webSources)
                }

                messageActions
            }

            if message.role != .user { Spacer(minLength: A2UIContentParser.mightContainA2UI(message.content) ? 8 : 48) }
        }
        .contextMenu {
            if !message.content.isEmpty {
                Button {
                    onCopy()
                } label: {
                    Label("Copiar Markdown", systemImage: "doc.on.doc")
                }
                if let onSaveToMemory {
                    Button {
                        onSaveToMemory()
                    } label: {
                        Label("Guardar en memoria", systemImage: "brain.head.profile")
                    }
                }
            }
            if message.role == .assistant && !message.isStreaming {
                Button {
                    onRegenerate()
                } label: {
                    Label("Regenerar", systemImage: "arrow.clockwise")
                }
                if !message.content.isEmpty {
                    Button {
                        onSpeak()
                    } label: {
                        Label(isSpeaking ? "Detener lectura" : "Leer en voz alta", systemImage: isSpeaking ? "stop.fill" : "speaker.wave.2")
                    }
                }
            }
            if message.role == .user && !message.isStreaming {
                Button {
                    onEdit()
                } label: {
                    Label("Editar y reenviar", systemImage: "pencil")
                }
            }
            if !message.isStreaming, let onBranch {
                Button {
                    onBranch()
                } label: {
                    Label("Bifurcar desde aquí", systemImage: "arrow.triangle.branch")
                }
            }
        }
    }

    private var bubbleContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let errorText = message.errorText, message.content.isEmpty {
                Label(errorText, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(.red)
            } else if message.role == .user {
                MarkdownMessageView(text: message.content, isUser: true)
            } else {
                if message.isStreaming, let toolStatus, !toolStatus.isEmpty {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.mini)
                        Image(systemName: "globe")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.accent)
                        Text(toolStatus)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppTheme.secondaryText)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(AppTheme.background.opacity(0.85))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(AppTheme.hairline, lineWidth: 1)
                    )
                }
                let segments = A2UIContentParser.parse(message.content, isStreaming: message.isStreaming)
                if segments.isEmpty {
                    MarkdownMessageView(text: message.isStreaming ? " " : "")
                } else {
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                        switch segment {
                        case .markdown(let md):
                            MarkdownMessageView(text: md)
                        case .a2ui(let rawJSON, let isComplete):
                            A2UIBubbleSurfaceView(
                                rawJSON: rawJSON,
                                isComplete: isComplete,
                                onAction: onA2UIAction
                            )
                        }
                    }
                }
                if message.isStreaming {
                    StreamingCaret()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(bubbleBackground)
        .clipShape(ChatBubbleShape(isUser: message.role == .user))
        .overlay(
            ChatBubbleShape(isUser: message.role == .user)
                .stroke(message.role == .user ? Color.clear : AppTheme.hairline, lineWidth: 1)
        )
        .foregroundStyle(message.role == .user ? Color.white : AppTheme.primaryText)
    }

    private var bubbleBackground: Color {
        if message.role == .user {
            return AppTheme.accentSolid
        }
        if message.errorText != nil && message.content.isEmpty {
            return Color.red.opacity(0.12)
        }
        return AppTheme.surface
    }

    private var attachmentGrid: some View {
        let images = message.orderedAttachments.compactMap { UIImage(data: $0.jpegData) }
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
            ForEach(Array(images.enumerated()), id: \.offset) { _, image in
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(minWidth: 96, minHeight: 96)
                    .frame(maxWidth: 180, maxHeight: 180)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .frame(maxWidth: 280, alignment: message.role == .user ? .trailing : .leading)
    }

    @ViewBuilder
    private func webSourcesStrip(_ sources: [WebSource]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "globe")
                    .font(.caption2.weight(.semibold))
                Text("Fuentes (\(sources.count))")
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(AppTheme.secondaryText)
            .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(sources) { source in
                        if let url = URL(string: source.url) {
                            Link(destination: url) {
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.up.right.square")
                                        .font(.caption2)
                                        .foregroundStyle(AppTheme.accent)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(source.host)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(AppTheme.primaryText)
                                            .lineLimit(1)
                                        Text(source.title)
                                            .font(.caption2)
                                            .foregroundStyle(AppTheme.secondaryText)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: 150, alignment: .leading)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(AppTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(AppTheme.hairline, lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private var documentChips: some View {
        VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 6) {
            ForEach(message.orderedDocuments, id: \.id) { document in
                DocumentChip(filename: document.filename, detail: documentDetail(document), removable: false)
            }
        }
    }

    private func documentDetail(_ document: DocumentAttachment) -> String {
        if let pages = document.pageCount {
            return "\(pages) pág. · \(document.characterCount) caracteres"
        }
        return "\(document.characterCount) caracteres"
    }

    @ViewBuilder
    private var messageActions: some View {
        if !message.isStreaming {
            HStack(spacing: 12) {
                if !message.content.isEmpty {
                    Button {
                        onCopy()
                    } label: {
                        Label("Copiar Markdown", systemImage: "doc.on.doc")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(AppTheme.secondaryText)
                }
                if message.role == .assistant {
                    Button {
                        onRegenerate()
                    } label: {
                        Label("Regenerar", systemImage: "arrow.clockwise")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(AppTheme.secondaryText)

                    if !message.content.isEmpty {
                        Button {
                            onSpeak()
                        } label: {
                            Label(isSpeaking ? "Detener" : "Escuchar", systemImage: isSpeaking ? "stop.fill" : "speaker.wave.2")
                                .font(.caption)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(AppTheme.secondaryText)
                    }

                    if let tokens = message.totalTokens, tokens > 0 {
                        Text(TokenFormatter.compact(tokens))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(AppTheme.secondaryText.opacity(0.85))
                            .monospacedDigit()
                    }
                }
                if message.role == .user {
                    Button {
                        onEdit()
                    } label: {
                        Label("Editar y reenviar", systemImage: "pencil")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(AppTheme.secondaryText)
                }
            }
            .padding(.horizontal, 4)
        }
    }
}

struct DocumentChip: View {
    let filename: String
    var detail: String? = nil
    var removable: Bool = false
    var onRemove: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "doc.text")
                .foregroundStyle(AppTheme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(filename)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryText)
                    .lineLimit(1)
                if let detail, !detail.isEmpty {
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }
            if removable, let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AppTheme.secondaryText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Quitar documento")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AppTheme.hairline, lineWidth: 1)
        )
    }
}

private struct StreamingCaret: View {
    @State private var visible = true

    var body: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(AppTheme.accent)
            .frame(width: 8, height: 16)
            .opacity(visible ? 1 : 0.15)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
                    visible = false
                }
            }
            .accessibilityHidden(true)
    }
}
