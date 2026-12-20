import SwiftUI

struct TemporaryChatView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SettingsStore.self) private var settings

    private struct EphemeralMessage: Identifiable {
        let id = UUID()
        let role: MessageRole
        var content: String
        var reasoning: String?
        var isStreaming: Bool = false
        var errorText: String? = nil
        var webSources: [WebSource] = []
        var totalTokens: Int? = nil
    }

    @State private var messages: [EphemeralMessage] = []
    @State private var draft = ""
    @State private var selectedProviderID: ProviderID = .nanBuilders
    @State private var selectedModel: String = ""
    @State private var webSearchEnabled = false
    @State private var a2uiEnabled = false
    @State private var isStreaming = false
    @State private var activeToolStatus: String?
    @State private var streamTask: Task<Void, Never>?
    @State private var initialized = false

    private let client = ChatAPIClient()

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isStreaming
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "eye.slash.fill")
                        .font(.caption.weight(.semibold))
                    Text("Temporal · No se guarda en el historial ni usa memoria")
                        .font(.caption.weight(.medium))
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.orange.opacity(0.14))
                .foregroundStyle(.orange)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            if messages.isEmpty {
                                VStack(spacing: 10) {
                                    Image(systemName: "eye.slash")
                                        .font(.system(size: 38))
                                        .foregroundStyle(.orange)
                                    Text("Chat temporal")
                                        .font(.headline)
                                        .foregroundStyle(AppTheme.primaryText)
                                    Text("Esta conversación vive solo en memoria y desaparece al cerrarla o reiniciarla.")
                                        .font(.subheadline)
                                        .foregroundStyle(AppTheme.secondaryText)
                                        .multilineTextAlignment(.center)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 52)
                                .padding(.horizontal, 20)
                            }

                            ForEach(messages) { message in
                                ephemeralBubble(message)
                                    .id(message.id)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: messages.last?.content) { _, _ in
                        if let lastID = messages.last?.id {
                            proxy.scrollTo(lastID, anchor: .bottom)
                        }
                    }
                }

                composerBar
            }
            .background(AppTheme.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") {
                        stopStreaming()
                        messages.removeAll()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .principal) {
                    Menu {
                        ForEach(settings.allProfiles) { profile in
                            Menu(profile.displayName) {
                                ForEach(settings.visibleModels(for: profile.id, alwaysInclude: selectedProviderID == profile.id ? selectedModel : nil), id: \.self) { model in
                                    Button {
                                        selectedProviderID = profile.id
                                        selectedModel = model
                                    } label: {
                                        if selectedProviderID == profile.id && selectedModel == model {
                                            Label(model, systemImage: "checkmark")
                                        } else {
                                            Text(model)
                                        }
                                    }
                                }
                            }
                        }
                    } label: {
                        VStack(spacing: 1) {
                            HStack(spacing: 4) {
                                Text("Chat temporal")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.primaryText)
                                Image(systemName: "chevron.down")
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.secondaryText)
                            }
                            Text("\(settings.profile(for: selectedProviderID).displayName) · \(selectedModel)")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.secondaryText)
                                .lineLimit(1)
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        stopStreaming()
                        messages.removeAll()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .disabled(messages.isEmpty && !isStreaming)
                    .accessibilityLabel("Vaciar chat temporal")
                }
            }
            .onAppear {
                if !initialized {
                    selectedProviderID = settings.selectedProviderID
                    selectedModel = settings.defaultModel(for: selectedProviderID)
                    webSearchEnabled = settings.webSearchEnabledByDefault
                    a2uiEnabled = settings.defaultA2UIEnabled
                    initialized = true
                }
            }
            .onDisappear {
                stopStreaming()
                messages.removeAll()
            }
        }
    }

    @ViewBuilder
    private func ephemeralBubble(_ message: EphemeralMessage) -> some View {
        HStack {
            if message.role == .user { Spacer(minLength: 48) }

            VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 8) {
                    if let err = message.errorText, message.content.isEmpty {
                        Label(err, systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.red)
                    } else if message.role == .user {
                        MarkdownMessageView(text: message.content, isUser: true)
                    } else {
                        if message.isStreaming, let status = activeToolStatus, !status.isEmpty {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.mini)
                                Text(status)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.secondaryText)
                            }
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
                                        onAction: { actionText in
                                            draft = actionText
                                            send()
                                        }
                                    )
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(message.role == .user ? AppTheme.accent : AppTheme.surface)
                .clipShape(ChatBubbleShape(isUser: message.role == .user))
                .foregroundStyle(message.role == .user ? Color.white : AppTheme.primaryText)

                if message.role == .assistant, let tokens = message.totalTokens, !message.isStreaming {
                    Text(TokenFormatter.compact(tokens))
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                        .monospacedDigit()
                        .padding(.horizontal, 4)
                }
            }

            if message.role != .user { Spacer(minLength: 24) }
        }
    }

    private var composerBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                togglePill(title: "Web", icon: "globe", isOn: webSearchEnabled) {
                    webSearchEnabled.toggle()
                }
                togglePill(title: "A2UI", icon: "sparkles.rectangle.stack", isOn: a2uiEnabled) {
                    a2uiEnabled.toggle()
                }
                Spacer()
            }
            .padding(.horizontal, 12)

            HStack(alignment: .bottom, spacing: 8) {
                TextField("Mensaje temporal…", text: $draft, axis: .vertical)
                    .lineLimit(1...5)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(AppTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(AppTheme.hairline, lineWidth: 0.75)
                    )

                if isStreaming {
                    Button {
                        stopStreaming()
                    } label: {
                        Image(systemName: "stop.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(.red)
                    }
                } else {
                    Button {
                        send()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(canSend ? AppTheme.accent : AppTheme.secondaryText.opacity(0.4))
                    }
                    .disabled(!canSend)
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(.vertical, 10)
        .background(AppTheme.background)
        .overlay(alignment: .top) {
            Divider().overlay(AppTheme.hairline)
        }
    }

    private func togglePill(title: String, icon: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(isOn ? AppTheme.accent.opacity(0.15) : AppTheme.surface)
            .foregroundStyle(isOn ? AppTheme.accent : AppTheme.secondaryText)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return }
        draft = ""

        messages.append(EphemeralMessage(role: .user, content: text))
        let assistant = EphemeralMessage(role: .assistant, content: "", isStreaming: true)
        let assistantID = assistant.id
        messages.append(assistant)

        let profile = settings.profile(for: selectedProviderID)
        let model = selectedModel
        let baseURL = settings.baseURL(for: profile.id)
        let apiKey = settings.apiKey(for: profile.id)
        let systemPrompt = settings.buildAdHocSystemPrompt(
            webSearchEnabled: webSearchEnabled,
            a2uiEnabled: a2uiEnabled,
            includeMemory: false
        )
        let webConfig = WebSearchConfig(
            enabled: webSearchEnabled,
            engine: settings.webSearchEngine,
            tavilyAPIKey: settings.tavilyAPIKey,
            braveAPIKey: settings.braveAPIKey,
            maxResults: settings.webSearchMaxResults
        )
        let turns = messages.dropLast().map {
            ChatTurn(role: ChatTurn.Role(rawValue: $0.role.rawValue) ?? .user, text: $0.content)
        }
        let promptChars = systemPrompt.count + turns.reduce(0) { $0 + $1.composedText.count }

        isStreaming = true
        activeToolStatus = nil
        streamTask = Task { @MainActor in
            var rawText = ""
            var promptTok = 0
            var completionTok = 0
            var sawUsage = false
            do {
                let stream = client.streamChat(
                    profile: profile,
                    baseURL: baseURL,
                    apiKey: apiKey,
                    model: model,
                    systemPrompt: systemPrompt,
                    temperature: settings.defaultTemperature,
                    turns: turns,
                    webSearch: webConfig
                )
                for try await event in stream {
                    if Task.isCancelled { break }
                    switch event {
                    case .text(let delta):
                        activeToolStatus = nil
                        rawText += delta
                    case .reasoning:
                        break
                    case .toolStatus(let status):
                        activeToolStatus = status
                    case .webSources(let sources):
                        updateMessage(assistantID) { $0.webSources.append(contentsOf: sources) }
                    case .usage(let u):
                        promptTok += u.promptTokens
                        completionTok += u.completionTokens
                        sawUsage = true
                    case .resetContent:
                        rawText = ""
                        updateMessage(assistantID) { $0.content = "" }
                    }
                    let split = ThinkTagSplitter.split(rawText)
                    updateMessage(assistantID) { $0.content = split.visible }
                }

                let split = ThinkTagSplitter.split(rawText)
                let finalUsage = sawUsage && (promptTok > 0 || completionTok > 0)
                    ? TokenUsage(promptTokens: promptTok, completionTokens: completionTok, isEstimated: false)
                    : TokenUsage.estimate(promptChars: promptChars, completionChars: rawText.count)
                updateMessage(assistantID) {
                    $0.content = split.visible
                    $0.isStreaming = false
                    $0.totalTokens = finalUsage.totalTokens
                }
            } catch {
                let cancelled = error is CancellationError || Task.isCancelled
                updateMessage(assistantID) {
                    $0.isStreaming = false
                    if !cancelled {
                        $0.errorText = UserFacingError.message(for: error)
                    }
                }
            }
            activeToolStatus = nil
            isStreaming = false
            streamTask = nil
        }
    }

    private func updateMessage(_ id: UUID, _ mutate: (inout EphemeralMessage) -> Void) {
        guard let idx = messages.firstIndex(where: { $0.id == id }) else { return }
        mutate(&messages[idx])
    }

    private func stopStreaming() {
        streamTask?.cancel()
        streamTask = nil
        isStreaming = false
        activeToolStatus = nil
    }
}
