import SwiftData
import SwiftUI

struct ArenaView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(SettingsStore.self) private var settings

    var onSelectWinner: (Conversation) -> Void

    enum LayoutMode: String, CaseIterable, Identifiable {
        case stacked = "Apilado"
        case sideBySide = "A / B"
        var id: String { rawValue }
    }

    struct SlotState {
        var providerID: ProviderID
        var model: String
        var text: String = ""
        var reasoning: String = ""
        var isStreaming: Bool = false
        var toolStatus: String? = nil
        var webSources: [WebSource] = []
        var errorText: String? = nil
        var usage: TokenUsage? = nil
    }

    @State private var slotA = SlotState(providerID: .nanBuilders, model: "")
    @State private var slotB = SlotState(providerID: .openAI, model: "")
    @State private var promptDraft = ""
    @State private var lastPrompt = ""
    @State private var webSearchEnabled = false
    @State private var layoutMode: LayoutMode = .stacked
    @State private var taskA: Task<Void, Never>?
    @State private var taskB: Task<Void, Never>?
    @State private var initialized = false

    private let client = ChatAPIClient()

    private var isRunning: Bool {
        slotA.isStreaming || slotB.isStreaming
    }

    private var canSend: Bool {
        !promptDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isRunning
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                configBar

                Divider()
                    .overlay(AppTheme.hairline)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if !lastPrompt.isEmpty {
                            HStack {
                                Spacer(minLength: 36)
                                Text(lastPrompt)
                                    .font(.subheadline)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(AppTheme.accent)
                                    .foregroundStyle(.white)
                                    .clipShape(ChatBubbleShape(isUser: true))
                            }
                        } else {
                            emptyHint
                        }

                        if !lastPrompt.isEmpty {
                            if layoutMode == .stacked {
                                VStack(spacing: 12) {
                                    arenaCard(label: "Modelo A", slot: slotA, accent: AppTheme.accent)
                                    arenaCard(label: "Modelo B", slot: slotB, accent: .purple)
                                }
                            } else {
                                HStack(alignment: .top, spacing: 10) {
                                    arenaCard(label: "Modelo A", slot: slotA, accent: AppTheme.accent)
                                    arenaCard(label: "Modelo B", slot: slotB, accent: .purple)
                                }
                            }

                            if !isRunning && (!slotA.text.isEmpty || !slotB.text.isEmpty) {
                                winnerBar
                            }
                        }
                    }
                    .padding(14)
                }
                .background(AppTheme.background)

                composerBar
            }
            .background(AppTheme.background)
            .navigationTitle("Modo Arena")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") {
                        cancelAll()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Picker("Vista", selection: $layoutMode) {
                        ForEach(LayoutMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 132)
                }
            }
            .onAppear {
                if !initialized {
                    setupInitialModels()
                    initialized = true
                }
            }
            .onDisappear {
                cancelAll()
            }
        }
    }

    private var configBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                modelMenu(title: "A", tint: AppTheme.accent, slot: $slotA)
                modelMenu(title: "B", tint: .purple, slot: $slotB)
            }
            HStack {
                Button {
                    webSearchEnabled.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "globe")
                        Text("Web")
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(webSearchEnabled ? AppTheme.accent.opacity(0.15) : AppTheme.surface)
                    .foregroundStyle(webSearchEnabled ? AppTheme.accent : AppTheme.secondaryText)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Spacer()

                Text("Envía un prompt y compara 2 modelos en vivo")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(AppTheme.background)
    }

    private func modelMenu(title: String, tint: Color, slot: Binding<SlotState>) -> some View {
        let profile = settings.profile(for: slot.wrappedValue.providerID)
        return Menu {
            ForEach(settings.allProfiles) { prof in
                Menu(prof.displayName) {
                    let models = settings.visibleModels(for: prof.id, alwaysInclude: slot.wrappedValue.providerID == prof.id ? slot.wrappedValue.model : nil)
                    ForEach(models, id: \.self) { model in
                        Button {
                            slot.wrappedValue.providerID = prof.id
                            slot.wrappedValue.model = model
                        } label: {
                            if slot.wrappedValue.providerID == prof.id && slot.wrappedValue.model == model {
                                Label(model, systemImage: "checkmark")
                            } else {
                                Text(model)
                            }
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .background(tint)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 1) {
                    Text(profile.displayName)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                        .lineLimit(1)
                    Text(slot.wrappedValue.model)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.primaryText)
                        .lineLimit(1)
                }
                Spacer(minLength: 2)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(AppTheme.hairline, lineWidth: 0.75)
            )
        }
        .disabled(isRunning)
    }

    private func arenaCard(label: String, slot: SlotState, accent: Color) -> some View {
        let profile = settings.profile(for: slot.providerID)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(label)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(accent.opacity(0.16))
                    .foregroundStyle(accent)
                    .clipShape(Capsule())

                Text("\(profile.displayName) · \(slot.model)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryText)
                    .lineLimit(1)

                Spacer()

                if slot.isStreaming {
                    ProgressView()
                        .controlSize(.mini)
                } else if let usage = slot.usage {
                    Text(TokenFormatter.compact(usage.totalTokens))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(AppTheme.secondaryText)
                        .monospacedDigit()
                }
            }

            if let status = slot.toolStatus, slot.isStreaming {
                HStack(spacing: 6) {
                    Image(systemName: "globe")
                        .font(.caption2)
                        .foregroundStyle(accent)
                    Text(status)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }

            if let error = slot.errorText, slot.text.isEmpty {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
            } else if slot.text.isEmpty && slot.isStreaming {
                Text("Generando respuesta…")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryText)
            } else {
                MarkdownMessageView(text: slot.text)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(AppTheme.hairline, lineWidth: 1)
        )
    }

    private var winnerBar: some View {
        VStack(spacing: 8) {
            Text("¿Con qué respuesta quieres continuar?")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.secondaryText)
            HStack(spacing: 10) {
                Button {
                    promoteWinner(slotA)
                } label: {
                    Label("Seguir con Modelo A", systemImage: "arrow.right.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .disabled(slotA.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button {
                    promoteWinner(slotB)
                } label: {
                    Label("Seguir con Modelo B", systemImage: "arrow.right.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
                .disabled(slotB.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(.top, 4)
    }

    private var emptyHint: some View {
        VStack(spacing: 10) {
            Image(systemName: "square.split.2x1")
                .font(.system(size: 38))
                .foregroundStyle(AppTheme.accent)
            Text("Modo Arena")
                .font(.headline)
                .foregroundStyle(AppTheme.primaryText)
            Text("Elige dos modelos arriba, escribe un prompt y compara ambas respuestas en paralelo. Luego quédate con el ganador para seguir el hilo.")
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .padding(.horizontal, 16)
    }

    private var composerBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Escribe un prompt para comparar…", text: $promptDraft, axis: .vertical)
                .lineLimit(1...4)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(AppTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(AppTheme.hairline, lineWidth: 0.75)
                )

            if isRunning {
                Button {
                    cancelAll()
                } label: {
                    Image(systemName: "stop.circle.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(.red)
                }
            } else {
                Button {
                    runArena()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(canSend ? AppTheme.accent : AppTheme.secondaryText.opacity(0.4))
                }
                .disabled(!canSend)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppTheme.background)
        .overlay(alignment: .top) {
            Divider().overlay(AppTheme.hairline)
        }
    }

    private func setupInitialModels() {
        let profiles = settings.allProfiles
        let first = profiles.first ?? ProviderCatalog.profile(for: .nanBuilders)
        let second = profiles.dropFirst().first ?? first
        slotA.providerID = first.id
        slotA.model = settings.defaultModel(for: first.id)
        slotB.providerID = second.id
        let secondModels = settings.visibleModels(for: second.id)
        if second.id == first.id, let alt = secondModels.first(where: { $0 != slotA.model }) {
            slotB.model = alt
        } else {
            slotB.model = settings.defaultModel(for: second.id)
        }

#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-flagship-arena") {
            lastPrompt = "Resume en 3 puntos clave las ventajas de SwiftData frente a Core Data en iOS 17."
            slotA.text = "1. **Sintaxis declarativa con macros (@Model)**: eliminas el editor visual y defines el esquema en Swift puro.\n2. **Integración directa con SwiftUI (@Query)**: las vistas se actualizan solas sin controladores intermedios.\n3. **Migraciones ligeras automáticas**: añadir propiedades opcionales o con valor por defecto funciona sin pasos manuales."
            slotA.usage = TokenUsage(promptTokens: 68, completionTokens: 94, isEstimated: false)
            slotB.text = "1. **Menos código repetitivo**: un único archivo Swift sustituye el modelo visual y las subclases generadas.\n2. **Concurrencia moderna**: diseñado para async/await, @Observable y Swift 6.\n3. **Motor SQLite probado**: mantiene la fiabilidad de Core Data permitiendo migrar de forma gradual."
            slotB.usage = TokenUsage(promptTokens: 68, completionTokens: 89, isEstimated: false)
        }
#endif
    }

    private func runArena() {
        let prompt = promptDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        promptDraft = ""
        lastPrompt = prompt

        resetSlot(&slotA)
        resetSlot(&slotB)

        taskA = streamSlot(isSlotA: true, prompt: prompt)
        taskB = streamSlot(isSlotA: false, prompt: prompt)
    }

    private func resetSlot(_ slot: inout SlotState) {
        slot.text = ""
        slot.reasoning = ""
        slot.isStreaming = true
        slot.toolStatus = nil
        slot.webSources = []
        slot.errorText = nil
        slot.usage = nil
    }

    private func streamSlot(isSlotA: Bool, prompt: String) -> Task<Void, Never> {
        let current = isSlotA ? slotA : slotB
        let profile = settings.profile(for: current.providerID)
        let model = current.model
        let baseURL = settings.baseURL(for: profile.id)
        let apiKey = settings.apiKey(for: profile.id)
        let systemPrompt = settings.buildAdHocSystemPrompt(
            webSearchEnabled: webSearchEnabled,
            a2uiEnabled: false,
            includeMemory: false
        )
        let temperature = settings.defaultTemperature
        let webConfig = WebSearchConfig(
            enabled: webSearchEnabled,
            engine: settings.webSearchEngine,
            tavilyAPIKey: settings.tavilyAPIKey,
            braveAPIKey: settings.braveAPIKey,
            maxResults: settings.webSearchMaxResults
        )
        let turns = [ChatTurn(role: .user, text: prompt)]
        let promptChars = systemPrompt.count + prompt.count

        return Task { @MainActor in
            if settings.requiresAPIKey(for: profile) && apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                updateSlot(isSlotA: isSlotA) {
                    $0.errorText = APIClientError.missingAPIKey.errorDescription
                    $0.isStreaming = false
                }
                return
            }

            var rawText = ""
            var reasoning = ""
            var promptTok = 0
            var completionTok = 0
            var sawUsage = false
            var seenURLs = Set<String>()

            do {
                let stream = client.streamChat(
                    profile: profile,
                    baseURL: baseURL,
                    apiKey: apiKey,
                    model: model,
                    systemPrompt: systemPrompt,
                    temperature: temperature,
                    turns: turns,
                    webSearch: webConfig
                )
                for try await event in stream {
                    if Task.isCancelled { break }
                    switch event {
                    case .text(let delta):
                        rawText += delta
                        let split = ThinkTagSplitter.split(rawText)
                        updateSlot(isSlotA: isSlotA) {
                            $0.toolStatus = nil
                            $0.text = split.visible
                            $0.reasoning = split.reasoning
                        }
                    case .reasoning(let delta):
                        reasoning += delta
                        updateSlot(isSlotA: isSlotA) { $0.reasoning = reasoning }
                    case .toolStatus(let status):
                        updateSlot(isSlotA: isSlotA) { $0.toolStatus = status }
                    case .webSources(let sources):
                        let fresh = sources.filter { seenURLs.insert($0.url).inserted }
                        if !fresh.isEmpty {
                            updateSlot(isSlotA: isSlotA) { $0.webSources.append(contentsOf: fresh) }
                        }
                    case .usage(let u):
                        promptTok += u.promptTokens
                        completionTok += u.completionTokens
                        sawUsage = true
                    case .resetContent:
                        rawText = ""
                        updateSlot(isSlotA: isSlotA) { $0.text = "" }
                    }
                }

                let split = ThinkTagSplitter.split(rawText)
                let finalUsage: TokenUsage = sawUsage && (promptTok > 0 || completionTok > 0)
                    ? TokenUsage(promptTokens: promptTok, completionTokens: completionTok, isEstimated: false)
                    : TokenUsage.estimate(promptChars: promptChars, completionChars: rawText.count + reasoning.count)

                updateSlot(isSlotA: isSlotA) {
                    $0.text = split.visible
                    $0.isStreaming = false
                    $0.toolStatus = nil
                    if !Task.isCancelled && !split.visible.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        $0.usage = finalUsage
                    }
                }

                if !Task.isCancelled && !split.visible.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let record = TokenUsageRecord(
                        providerID: profile.id.rawValue,
                        providerName: profile.displayName,
                        model: model,
                        promptTokens: finalUsage.promptTokens,
                        completionTokens: finalUsage.completionTokens,
                        totalTokens: finalUsage.totalTokens,
                        isEstimated: finalUsage.isEstimated,
                        conversationID: nil
                    )
                    modelContext.insert(record)
                    try? modelContext.save()
                }
            } catch {
                let cancelled = error is CancellationError || Task.isCancelled
                updateSlot(isSlotA: isSlotA) {
                    $0.isStreaming = false
                    $0.toolStatus = nil
                    if !cancelled {
                        $0.errorText = UserFacingError.message(for: error)
                    }
                }
            }
        }
    }

    private func updateSlot(isSlotA: Bool, _ mutate: (inout SlotState) -> Void) {
        if isSlotA {
            mutate(&slotA)
        } else {
            mutate(&slotB)
        }
    }

    private func cancelAll() {
        taskA?.cancel()
        taskB?.cancel()
        taskA = nil
        taskB = nil
        slotA.isStreaming = false
        slotB.isStreaming = false
    }

    private func promoteWinner(_ slot: SlotState) {
        let conversation = Conversation(
            title: ChatTitle.make(from: lastPrompt, hasImages: false, hasDocuments: false),
            providerOverride: slot.providerID.rawValue,
            modelOverride: slot.model,
            webSearchEnabledOverride: webSearchEnabled
        )
        let userMsg = ChatMessage(role: .user, content: lastPrompt, conversation: conversation)
        let assistantMsg = ChatMessage(
            role: .assistant,
            content: slot.text,
            reasoningContent: slot.reasoning.isEmpty ? nil : slot.reasoning,
            promptTokens: slot.usage?.promptTokens,
            completionTokens: slot.usage?.completionTokens,
            conversation: conversation
        )
        assistantMsg.webSources = slot.webSources
        modelContext.insert(conversation)
        modelContext.insert(userMsg)
        modelContext.insert(assistantMsg)
        conversation.messages.append(userMsg)
        conversation.messages.append(assistantMsg)
        try? modelContext.save()
        dismiss()
        onSelectWinner(conversation)
    }
}
