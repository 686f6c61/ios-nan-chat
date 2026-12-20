import SwiftData
import SwiftUI

struct ChatView: View {
    let conversationID: UUID
    var onSelectConversation: ((UUID) -> Void)? = nil

    @Environment(\.modelContext) private var modelContext
    @Environment(SettingsStore.self) private var settings
    @Query private var conversations: [Conversation]
    @Query private var projects: [ProjectFolder]

    @State private var session = ChatSessionController()
    @State private var shareURL: URL?
    @State private var memoryDraftText: String?
    @State private var showVoiceConversation = false
    @State private var showManagePresets = false
    @State private var showWritingStyle = false
    @FocusState private var composerFocused: Bool

    init(conversationID: UUID, onSelectConversation: ((UUID) -> Void)? = nil) {
        self.conversationID = conversationID
        self.onSelectConversation = onSelectConversation
        let id = conversationID
        _conversations = Query(filter: #Predicate<Conversation> { $0.id == id })
    }

    var body: some View {
        Group {
            if let conversation {
                chatBody(conversation)
            } else {
                ContentUnavailableView(
                    "Conversación no disponible",
                    systemImage: "exclamationmark.bubble",
                    description: Text("Este chat ya no existe o se eliminó.")
                )
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            if session.isStreaming {
                session.stop()
            }
            session.playback.stop()
            session.dictation.stop()
        }
    }

    private var conversation: Conversation? {
        conversations.first
    }

    @ViewBuilder
    private func chatBody(_ conversation: Conversation) -> some View {
        VStack(spacing: 0) {
            if let banner = session.bannerError {
                errorBanner(banner)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if conversation.orderedMessages.isEmpty {
                            emptyChatView(for: conversation)
                        }

                        ForEach(conversation.orderedMessages, id: \.id) { message in
                            MessageBubbleView(
                                message: message,
                                isSpeaking: session.playback.speakingMessageID == message.id,
                                onCopy: { session.copy(message.content) },
                                onRegenerate: {
                                    session.regenerate(
                                        message: message,
                                        conversation: conversation,
                                        settings: settings,
                                        context: modelContext
                                    )
                                },
                                onEdit: {
                                    session.beginEditing(message)
                                },
                                onSpeak: {
                                    session.playback.toggle(messageID: message.id, text: message.content)
                                },
                                onA2UIAction: { actionText in
                                    session.sendA2UIAction(
                                        text: actionText,
                                        conversation: conversation,
                                        settings: settings,
                                        context: modelContext
                                    )
                                },
                                onSaveToMemory: {
                                    memoryDraftText = message.content
                                },
                                onBranch: {
                                    if let branched = ConversationBrancher.branch(
                                        conversation: conversation,
                                        upTo: message,
                                        in: modelContext
                                    ) {
                                        onSelectConversation?(branched.id)
                                    }
                                },
                                toolStatus: message.isStreaming ? session.activeToolStatus : nil
                            )
                            .id(message.id)
                        }

                        Color.clear
                            .frame(height: 1)
                            .id("bottom-anchor")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 16)
                }
                .scrollDismissesKeyboard(.interactively)
                .background(AppTheme.background)
                .safeAreaInset(edge: .top, spacing: 0) {
                    HStack(spacing: 8) {
                        Spacer(minLength: 0)
                        ProviderSwitcherView(conversation: conversation)
                        PresetSwitcherPill(
                            conversation: conversation,
                            onSelectPreset: { preset in
                                applyPresetToChat(
                                    preset,
                                    conversation: conversation,
                                    prefillStarter: conversation.orderedMessages.isEmpty
                                )
                            },
                            onManagePresets: { showManagePresets = true },
                            onOpenWritingStyle: { showWritingStyle = true }
                        )
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(AppTheme.background.opacity(0.96))
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(AppTheme.hairline)
                            .frame(height: 0.75)
                    }
                }
                .onChange(of: scrollSignature(conversation)) { _, _ in
                    withAnimation(.easeOut(duration: 0.18)) {
                        proxy.scrollTo("bottom-anchor", anchor: .bottom)
                    }
                }
                .onAppear {
                    proxy.scrollTo("bottom-anchor", anchor: .bottom)
                    consumeRouterPendingInputs(for: conversation)
#if DEBUG
                    if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-web-search-live"),
                       conversation.orderedMessages.isEmpty,
                       !session.isStreaming {
                        let prompt: String
                        if idx + 1 < ProcessInfo.processInfo.arguments.count,
                           !ProcessInfo.processInfo.arguments[idx + 1].hasPrefix("-") {
                            prompt = ProcessInfo.processInfo.arguments[idx + 1]
                        } else {
                            prompt = "¿Qué tiempo hace hoy en Sevilla? Responde en 3 líneas con fuentes."
                        }
                        session.draft = prompt
                        session.send(conversation: conversation, settings: settings, context: modelContext)
                    }
#endif
                }
            }

            ComposerView(
                session: session,
                isA2UIEnabled: settings.resolvedA2UIEnabled(for: conversation),
                onToggleA2UI: {
                    let current = settings.resolvedA2UIEnabled(for: conversation)
                    conversation.a2uiEnabledOverride = !current
                    conversation.touch()
                    try? modelContext.save()
                },
                isWebSearchEnabled: settings.resolvedWebSearchEnabled(for: conversation),
                onToggleWebSearch: {
                    let current = settings.resolvedWebSearchEnabled(for: conversation)
                    conversation.webSearchEnabledOverride = !current
                    conversation.touch()
                    try? modelContext.save()
                },
                onOpenVoiceConversation: {
                    showVoiceConversation = true
                },
                onSend: {
                    session.send(
                        conversation: conversation,
                        settings: settings,
                        context: modelContext
                    )
                },
                onStop: {
                    session.stop()
                }
            )
        }
        .navigationTitle(conversation.title)
        .toolbar {
            ToolbarItem(placement: .principal) {
                HStack(spacing: 6) {
                    if let project = projects.first(where: { $0.id == conversation.projectID }) {
                        Image(systemName: project.icon)
                            .font(.caption)
                            .foregroundStyle(Color(hex: project.colorHex))
                    }
                    Text(conversation.title)
                        .font(.headline)
                        .foregroundStyle(AppTheme.primaryText)
                        .lineLimit(1)
                    let totalTok = conversation.orderedMessages.compactMap(\.totalTokens).reduce(0, +)
                    if totalTok > 0 {
                        Text(TokenFormatter.compact(totalTok))
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(AppTheme.surface)
                            .foregroundStyle(AppTheme.secondaryText)
                            .clipShape(Capsule())
                            .monospacedDigit()
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 10) {
                    Button {
                        showVoiceConversation = true
                    } label: {
                        Image(systemName: "waveform.circle")
                    }
                    .disabled(session.isStreaming)
                    .accessibilityLabel("Modo conversación por voz")

                    Menu {
                    Button {
                        session.showChatSettings = true
                    } label: {
                        Label("Ajustes de este chat", systemImage: "slider.horizontal.3")
                    }
                    Button {
                        conversation.isPinned.toggle()
                        conversation.touch()
                        try? modelContext.save()
                    } label: {
                        Label(conversation.isPinned ? "Desfijar" : "Fijar", systemImage: conversation.isPinned ? "pin.slash" : "pin")
                    }
                    Button {
                        let current = settings.resolvedWebSearchEnabled(for: conversation)
                        conversation.webSearchEnabledOverride = !current
                        conversation.touch()
                        try? modelContext.save()
                    } label: {
                        let active = settings.resolvedWebSearchEnabled(for: conversation)
                        Label(active ? "Desactivar Búsqueda web" : "Activar Búsqueda web", systemImage: "globe")
                    }
                    Button {
                        let current = settings.resolvedA2UIEnabled(for: conversation)
                        conversation.a2uiEnabledOverride = !current
                        conversation.touch()
                        try? modelContext.save()
                    } label: {
                        let active = settings.resolvedA2UIEnabled(for: conversation)
                        Label(active ? "Desactivar Modo A2UI" : "Activar Modo A2UI", systemImage: "sparkles.rectangle.stack")
                    }
                    Button {
                        session.insertA2UIDemo(conversation: conversation, context: modelContext)
                    } label: {
                        Label("Insertar demo A2UI", systemImage: "rectangle.stack.badge.play")
                    }
                    Button {
                        exportMarkdown(conversation)
                    } label: {
                        Label("Exportar Markdown", systemImage: "square.and.arrow.up")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Más acciones")
                }
            }
        }
        .background(AppTheme.background)
        .sheet(isPresented: $session.showChatSettings) {
            ChatSettingsView(conversation: conversation)
        }
        .sheet(isPresented: $session.showCamera) {
            CameraPicker { image in
                if let jpeg = ImageProcessor.jpegData(from: image) {
                    session.addJPEG(jpeg)
                } else {
                    session.bannerError = APIClientError.imageProcessing.errorDescription
                }
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: editSheetPresented) {
            editSheet(conversation)
        }
        .sheet(isPresented: sharePresented) {
            if let shareURL {
                ShareLink(item: shareURL) {
                    Label("Compartir Markdown", systemImage: "square.and.arrow.up")
                }
                .padding()
                .presentationDetents([.medium])
            }
        }
        .sheet(isPresented: Binding(
            get: { memoryDraftText != nil },
            set: { if !$0 { memoryDraftText = nil } }
        )) {
            if let memoryDraftText {
                MemoryItemEditorSheet(existing: nil, initialText: memoryDraftText)
            }
        }
        .sheet(isPresented: $showManagePresets) {
            NavigationStack {
                PromptPresetsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Listo") { showManagePresets = false }
                        }
                    }
            }
        }
        .sheet(isPresented: $showWritingStyle) {
            NavigationStack {
                WritingStyleSettingsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Listo") { showWritingStyle = false }
                        }
                    }
            }
        }
        .fullScreenCover(isPresented: $showVoiceConversation) {
            VoiceConversationView(conversation: conversation)
        }
    }

    private func applyPresetToChat(_ preset: PromptPreset?, conversation: Conversation, prefillStarter: Bool) {
        let previousStarter = settings.activePreset(for: conversation)?.trimmedStarterPrompt
        settings.applyPreset(preset, to: conversation)
        try? modelContext.save()

        guard prefillStarter else { return }
        let currentDraft = session.draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let wasPreviousStarter = previousStarter != nil && session.draft == previousStarter
        if let starter = preset?.trimmedStarterPrompt, (currentDraft.isEmpty || wasPreviousStarter) {
            session.draft = starter
        } else if preset == nil && wasPreviousStarter {
            session.draft = ""
        }
    }

    @ViewBuilder
    private func emptyChatView(for conversation: Conversation) -> some View {
        let activePreset = settings.activePreset(for: conversation)
        let presetColumns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]

        VStack(spacing: 18) {
            VStack(spacing: 8) {
                ChatEmblemView(size: 46)
                Text("¿En qué trabajamos?")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryText)
                Text("Elige un preset para arrancar con contexto, temperatura y búsqueda listos, o escribe directamente.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }
            .padding(.top, 12)

            if let activePreset {
                HStack(spacing: 10) {
                    Image(systemName: activePreset.resolvedIcon)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(BrandTheme.accentText)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Preset activo: \(activePreset.name)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.primaryText)
                        if !activePreset.metadataBadges.isEmpty {
                            Text(activePreset.metadataBadges.joined(separator: " · "))
                                .font(.caption2)
                                .foregroundStyle(BrandTheme.accentText)
                        }
                    }
                    Spacer(minLength: 0)
                    Button {
                        applyPresetToChat(nil, conversation: conversation, prefillStarter: true)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Quitar preset activo")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(BrandTheme.accentDim)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(BrandTheme.accentBorder, lineWidth: 1)
                )
            }

            if !settings.allPromptPresets.isEmpty {
                LazyVGrid(columns: presetColumns, spacing: 10) {
                    ForEach(settings.allPromptPresets) { preset in
                        let isSelected = activePreset?.id == preset.id
                        Button {
                            applyPresetToChat(
                                isSelected ? nil : preset,
                                conversation: conversation,
                                prefillStarter: true
                            )
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 6) {
                                    Image(systemName: preset.resolvedIcon)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(isSelected ? BrandTheme.accentText : AppTheme.accent)
                                    Spacer(minLength: 0)
                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundStyle(BrandTheme.accentText)
                                    } else if preset.webSearchPreferred == true {
                                        Image(systemName: "globe")
                                            .font(.caption2)
                                            .foregroundStyle(AppTheme.secondaryText)
                                    }
                                }

                                Text(preset.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.primaryText)
                                    .lineLimit(1)

                                Text(preset.subtitle ?? preset.prompt)
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.secondaryText)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)

                                if !preset.metadataBadges.isEmpty {
                                    Text(preset.metadataBadges.prefix(2).joined(separator: " · "))
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(isSelected ? BrandTheme.accentText : AppTheme.secondaryText)
                                        .lineLimit(1)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                            .padding(11)
                            .background(isSelected ? BrandTheme.accentDim : AppTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(isSelected ? BrandTheme.accentBorder : AppTheme.hairline, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 10) {
                Button {
                    showManagePresets = true
                } label: {
                    Label("Gestionar presets", systemImage: "slider.horizontal.3")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(AppTheme.surface)
                        .foregroundStyle(AppTheme.secondaryText)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(AppTheme.hairline, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    showWritingStyle = true
                } label: {
                    let count = settings.writingStyle.activeRuleCount
                    Label(
                        count > 0 ? "Estilo (\(count))" : "Personalidad y estilo",
                        systemImage: "pencil.and.outline"
                    )
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(count > 0 ? BrandTheme.accentDim : AppTheme.surface)
                    .foregroundStyle(count > 0 ? BrandTheme.accentText : AppTheme.secondaryText)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(count > 0 ? BrandTheme.accentBorder : AppTheme.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(text)
                .font(.subheadline)
            Spacer()
            Button {
                session.bannerError = nil
            } label: {
                Image(systemName: "xmark")
            }
            .accessibilityLabel("Cerrar aviso")
        }
        .foregroundStyle(.white)
        .padding(12)
        .background(Color.red.gradient)
    }

    private var editSheetPresented: Binding<Bool> {
        Binding(
            get: { session.editingMessageID != nil },
            set: { if !$0 { session.cancelEditing() } }
        )
    }

    private var sharePresented: Binding<Bool> {
        Binding(
            get: { shareURL != nil },
            set: { if !$0 { shareURL = nil } }
        )
    }

    @ViewBuilder
    private func editSheet(_ conversation: Conversation) -> some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Edita el mensaje. Se eliminarán las respuestas posteriores y se generará una nueva.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
                TextEditor(text: $session.editingDraft)
                    .padding(8)
                    .background(AppTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .padding()
            .background(AppTheme.background)
            .navigationTitle("Editar y reenviar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { session.cancelEditing() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Reenviar") {
                        session.confirmEdit(
                            conversation: conversation,
                            settings: settings,
                            context: modelContext
                        )
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func exportMarkdown(_ conversation: Conversation) {
        session.prepareExport(conversation: conversation, settings: settings)
        guard let markdown = session.exportMarkdown else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(session.exportFilename)
        do {
            try markdown.write(to: url, atomically: true, encoding: .utf8)
            shareURL = url
        } catch {
            session.bannerError = "No se pudo preparar el archivo Markdown."
        }
    }

    private func scrollSignature(_ conversation: Conversation) -> String {
        let last = conversation.orderedMessages.last
        return "\(conversation.orderedMessages.count)-\(last?.content.count ?? 0)-\(last?.reasoningContent?.count ?? 0)-\(last?.isStreaming ?? false)"
    }

    private func consumeRouterPendingInputs(for conversation: Conversation) {
        let router = AppActionRouter.shared
        if let draft = router.pendingDraftByConversation.removeValue(forKey: conversation.id) {
            session.draft = draft
        }
        if let imgData = router.pendingImageByConversation.removeValue(forKey: conversation.id) {
            session.addJPEG(imgData)
        }
        if router.pendingAutoSendConversations.remove(conversation.id) != nil {
            if session.canSend {
                session.send(conversation: conversation, settings: settings, context: modelContext)
            }
        } else if router.pendingAutoVoiceConversations.remove(conversation.id) != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                showVoiceConversation = true
            }
        }
    }
}
