import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct ComposerView: View {
    @Bindable var session: ChatSessionController
    var isA2UIEnabled: Bool = false
    var onToggleA2UI: (() -> Void)? = nil
    var isWebSearchEnabled: Bool = false
    var onToggleWebSearch: (() -> Void)? = nil
    var onOpenVoiceConversation: (() -> Void)? = nil
    var onSend: () -> Void
    var onStop: () -> Void

    @State private var pickerItems: [PhotosPickerItem] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !session.pendingAttachments.isEmpty || !session.pendingDocuments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(session.pendingAttachments) { attachment in
                            AttachmentThumbnail(attachment: attachment) {
                                session.removeAttachment(attachment.id)
                            }
                        }
                        ForEach(session.pendingDocuments) { document in
                            DocumentChip(
                                filename: document.filename,
                                detail: document.wasTruncated ? "Truncado a 60.000 caracteres" : "\(document.characterCount) caracteres",
                                removable: true
                            ) {
                                session.removeDocument(document.id)
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }

            if onToggleA2UI != nil || onToggleWebSearch != nil || onOpenVoiceConversation != nil {
                HStack(spacing: 8) {
                    if let onToggleWebSearch {
                        Button(action: onToggleWebSearch) {
                            HStack(spacing: 5) {
                                Image(systemName: "globe")
                                    .font(.caption.weight(.semibold))
                                Text("Web")
                                    .font(.caption.weight(.semibold))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(isWebSearchEnabled ? AppTheme.accent.opacity(0.16) : AppTheme.surface)
                            .foregroundStyle(isWebSearchEnabled ? AppTheme.accent : AppTheme.secondaryText)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(isWebSearchEnabled ? AppTheme.accent.opacity(0.45) : AppTheme.hairline, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(session.isStreaming)
                        .accessibilityLabel(isWebSearchEnabled ? "Desactivar búsqueda web" : "Activar búsqueda web")
                    }

                    if let onToggleA2UI {
                        Button(action: onToggleA2UI) {
                            HStack(spacing: 5) {
                                Image(systemName: isA2UIEnabled ? "sparkles.rectangle.stack.fill" : "sparkles.rectangle.stack")
                                    .font(.caption.weight(.semibold))
                                Text(isA2UIEnabled ? "A2UI activo" : "A2UI")
                                    .font(.caption.weight(.semibold))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(isA2UIEnabled ? AppTheme.accent.opacity(0.16) : AppTheme.surface)
                            .foregroundStyle(isA2UIEnabled ? AppTheme.accent : AppTheme.secondaryText)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(isA2UIEnabled ? AppTheme.accent.opacity(0.45) : AppTheme.hairline, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(session.isStreaming)
                        .accessibilityLabel(isA2UIEnabled ? "Desactivar modo A2UI" : "Activar modo A2UI")
                    }

                    Spacer()

                    if let onOpenVoiceConversation {
                        Button(action: onOpenVoiceConversation) {
                            HStack(spacing: 5) {
                                Image(systemName: "waveform.circle.fill")
                                    .font(.caption.weight(.semibold))
                                Text("Voz")
                                    .font(.caption.weight(.semibold))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(AppTheme.surface)
                            .foregroundStyle(AppTheme.accent)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(AppTheme.accent.opacity(0.35), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(session.isStreaming)
                        .accessibilityLabel("Modo conversación por voz")
                    }
                }
            }

            HStack(alignment: .bottom, spacing: 8) {
                PhotosPicker(
                    selection: $pickerItems,
                    maxSelectionCount: 6,
                    matching: .images
                ) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 20))
                        .foregroundStyle(AppTheme.accent)
                        .frame(width: 28, height: 32)
                }
                .disabled(session.isStreaming)
                .accessibilityLabel("Adjuntar fotos")

                Button {
                    session.showCamera = true
                } label: {
                    Image(systemName: "camera")
                        .font(.system(size: 20))
                        .foregroundStyle(AppTheme.accent)
                        .frame(width: 28, height: 32)
                }
                .disabled(session.isStreaming)
                .accessibilityLabel("Hacer una foto")

                Button {
                    session.showDocumentPicker = true
                } label: {
                    Image(systemName: "paperclip")
                        .font(.system(size: 20))
                        .foregroundStyle(AppTheme.accent)
                        .frame(width: 28, height: 32)
                }
                .disabled(session.isStreaming)
                .accessibilityLabel("Adjuntar documento")

                Button {
                    session.toggleDictation()
                } label: {
                    Image(systemName: session.dictation.isRecording ? "mic.fill" : "mic")
                        .font(.system(size: 20))
                        .foregroundStyle(session.dictation.isRecording ? Color.red : AppTheme.accent)
                        .frame(width: 28, height: 32)
                        .scaleEffect(session.dictation.isRecording ? 1.12 : 1)
                        .animation(
                            session.dictation.isRecording
                                ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true)
                                : .default,
                            value: session.dictation.isRecording
                        )
                }
                .disabled(session.isStreaming)
                .accessibilityLabel(session.dictation.isRecording ? "Detener dictado" : "Dictar mensaje")

                TextField("Escribe un mensaje…", text: $session.draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...6)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(AppTheme.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(session.dictation.isRecording ? Color.red.opacity(0.55) : AppTheme.hairline, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .disabled(session.isStreaming)

                if session.isStreaming {
                    Button(action: onStop) {
                        Image(systemName: "stop.circle.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(.red)
                    }
                    .accessibilityLabel("Detener")
                } else {
                    Button(action: onSend) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(session.canSend ? AppTheme.accent : AppTheme.secondaryText)
                    }
                    .disabled(!session.canSend)
                    .accessibilityLabel("Enviar")
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppTheme.background)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppTheme.hairline)
                .frame(height: 1)
        }
        .fileImporter(
            isPresented: $session.showDocumentPicker,
            allowedContentTypes: DocumentAttachmentService.supportedTypes,
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                session.importDocuments(from: urls)
            case .failure:
                session.bannerError = "No se pudo abrir el documento."
            }
        }
        .onChange(of: pickerItems) { _, newItems in
            Task {
                await loadPickerItems(newItems)
            }
        }
    }

    private func loadPickerItems(_ items: [PhotosPickerItem]) async {
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let jpeg = ImageProcessor.jpegData(from: data) {
                await MainActor.run {
                    session.addJPEG(jpeg)
                }
            }
        }
        await MainActor.run {
            pickerItems = []
        }
    }
}

struct AttachmentThumbnail: View {
    let attachment: PendingAttachment
    var onRemove: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if let image = attachment.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 72, height: 72)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(AppTheme.surface)
                    .frame(width: 72, height: 72)
            }

            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .black.opacity(0.65))
                    .font(.system(size: 18))
            }
            .offset(x: 6, y: -6)
            .accessibilityLabel("Quitar imagen")
        }
    }
}
