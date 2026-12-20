import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SettingsStore.self) private var settings

    @State private var selectedConversationID: UUID?
    @State private var showSettings = false
    @State private var showArena = false
    @State private var showTemporaryChat = false
    @State private var openTokenAdminDirectly = false
    @State private var openHelpDirectly = false
    @State private var openModelsDirectly = false
    @State private var columnVisibility = NavigationSplitViewVisibility.automatic

    private let router = AppActionRouter.shared

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            ConversationListView(
                selectedConversationID: $selectedConversationID,
                showSettings: $showSettings,
                showArena: $showArena,
                showTemporaryChat: $showTemporaryChat
            )
        } detail: {
            if let selectedConversationID {
                ChatView(conversationID: selectedConversationID) { nextID in
                    self.selectedConversationID = nextID
                    columnVisibility = .detailOnly
                }
            } else {
                ContentUnavailableView(
                    "Elige una conversación",
                    systemImage: "bubble.left.and.bubble.right",
                    description: Text("Selecciona un chat de la lista, crea uno nuevo o prueba el Modo Arena.")
                )
                .foregroundStyle(AppTheme.secondaryText)
            }
        }
        .background(AppTheme.background)
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .fullScreenCover(isPresented: $showArena) {
            ArenaView { winnerConversation in
                selectedConversationID = winnerConversation.id
                columnVisibility = .detailOnly
            }
        }
        .fullScreenCover(isPresented: $showTemporaryChat) {
            TemporaryChatView()
        }
        .sheet(isPresented: $openTokenAdminDirectly) {
            NavigationStack {
                TokenUsageAdminView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Listo") { openTokenAdminDirectly = false }
                        }
                    }
            }
        }
        .sheet(isPresented: $openHelpDirectly) {
            NavigationStack {
                HelpAndPrivacyView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Listo") { openHelpDirectly = false }
                        }
                    }
            }
        }
        .sheet(isPresented: $openModelsDirectly) {
            NavigationStack {
                ModelVisibilityView(provider: .nanBuilders)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Listo") { openModelsDirectly = false }
                        }
                    }
            }
        }
        .onChange(of: router.pendingAction) { _, newAction in
            guard newAction != nil else { return }
            handlePendingRouterAction()
        }
        .task {
            ConversationMaintenance.repairInterruptedStreams(in: modelContext)
            handlePendingRouterAction()
#if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-flagship-arena") {
                showArena = true
                return
            }
            if args.contains("-flagship-tokens") {
                seedShowcaseTokenUsageIfNeeded()
                openTokenAdminDirectly = true
                return
            }
            if args.contains("-flagship-projects") {
                seedShowcaseProjectsIfNeeded()
                columnVisibility = .all
                return
            }
            if args.contains("-flagship-settings") {
                showSettings = true
                return
            }
            if args.contains("-flagship-help") {
                openHelpDirectly = true
                return
            }
            if args.contains("-flagship-models") {
                openModelsDirectly = true
                return
            }
            if args.contains("-web-search-live"),
               selectedConversationID == nil {
                let liveConv = Conversation(
                    title: "Búsqueda web en vivo",
                    a2uiEnabledOverride: false,
                    webSearchEnabledOverride: true
                )
                modelContext.insert(liveConv)
                try? modelContext.save()
                selectedConversationID = liveConv.id
                columnVisibility = .detailOnly
                return
            }
            if let idx = args.firstIndex(of: "-a2ui-fixture"),
               idx + 1 < args.count,
               selectedConversationID == nil {
                let path = args[idx + 1]
                struct Fixture: Decodable {
                    let title: String
                    let userPrompt: String
                    let assistantResponse: String
                }
                if let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
                   let fixture = try? JSONDecoder().decode(Fixture.self, from: data) {
                    let conv = Conversation(title: fixture.title, a2uiEnabledOverride: true)
                    let userMsg = ChatMessage(role: .user, content: fixture.userPrompt, conversation: conv)
                    let assistantMsg = ChatMessage(role: .assistant, content: fixture.assistantResponse, conversation: conv)
                    modelContext.insert(conv)
                    modelContext.insert(userMsg)
                    modelContext.insert(assistantMsg)
                    conv.messages.append(userMsg)
                    conv.messages.append(assistantMsg)
                    try? modelContext.save()
                    selectedConversationID = conv.id
                    columnVisibility = .detailOnly
                    return
                }
            }
#endif
            if ProcessInfo.processInfo.arguments.contains("-a2ui-demo"), selectedConversationID == nil {
                let demo = Conversation(title: "Demo A2UI v1.0", a2uiEnabledOverride: true)
                let userMsg = ChatMessage(role: .user, content: A2UIPromptBuilder.demoUserPrompt, conversation: demo)
                let assistantMsg = ChatMessage(role: .assistant, content: A2UIPromptBuilder.demoAssistantMessage, conversation: demo)
                modelContext.insert(demo)
                modelContext.insert(userMsg)
                modelContext.insert(assistantMsg)
                demo.messages.append(userMsg)
                demo.messages.append(assistantMsg)
                try? modelContext.save()
                selectedConversationID = demo.id
                columnVisibility = .detailOnly
            }
        }
    }

    private func handlePendingRouterAction() {
        guard let action = router.consumeAction() else { return }
        switch action {
        case .newChat(let prompt, let autoSend):
            let conv = Conversation()
            settings.applyDefaults(to: conv)
            modelContext.insert(conv)
            try? modelContext.save()
            if let prompt, !prompt.isEmpty {
                router.pendingDraftByConversation[conv.id] = prompt
                if autoSend {
                    router.pendingAutoSendConversations.insert(conv.id)
                }
            }
            selectedConversationID = conv.id
            columnVisibility = .detailOnly

        case .startVoiceChat:
            let conv = Conversation(title: "Chat por voz")
            settings.applyDefaults(to: conv)
            modelContext.insert(conv)
            try? modelContext.save()
            router.pendingAutoVoiceConversations.insert(conv.id)
            selectedConversationID = conv.id
            columnVisibility = .detailOnly

        case .openTemporaryChat:
            showTemporaryChat = true

        case .openArena:
            showArena = true

        case .sharedPayload(let text, let url, let fromPasteboard):
            var composedParts: [String] = []
            var attachedImageData: Data? = nil

            if fromPasteboard, let payload = AppActionRouter.readPasteboardSharePayload() {
                if let u = payload.url, !u.isEmpty { composedParts.append(u) }
                if let t = payload.text, !t.isEmpty { composedParts.append(t) }
                if let b64 = payload.imageBase64, let data = Data(base64Encoded: b64) {
                    attachedImageData = data
                }
            } else {
                if let url, !url.isEmpty { composedParts.append(url) }
                if let text, !text.isEmpty { composedParts.append(text) }
            }

            let draftText: String
            if composedParts.isEmpty && attachedImageData != nil {
                draftText = "Analiza esta imagen compartida."
            } else if composedParts.count == 1, composedParts[0].hasPrefix("http") {
                draftText = "Resume y analiza este enlace:\n\(composedParts[0])"
            } else {
                draftText = composedParts.joined(separator: "\n\n")
            }

            let conv = Conversation(
                title: "Compartido",
                webSearchEnabledOverride: draftText.contains("http") ? true : nil
            )
            settings.applyDefaults(to: conv)
            modelContext.insert(conv)
            try? modelContext.save()
            if !draftText.isEmpty {
                router.pendingDraftByConversation[conv.id] = draftText
            }
            if let attachedImageData {
                router.pendingImageByConversation[conv.id] = attachedImageData
            }
            selectedConversationID = conv.id
            columnVisibility = .detailOnly
        }
    }

#if DEBUG
    private func seedShowcaseTokenUsageIfNeeded() {
        let existing = (try? modelContext.fetch(FetchDescriptor<TokenUsageRecord>())) ?? []
        guard existing.isEmpty else { return }
        let now = Date()
        let cal = Calendar.current
        let lastMonth = cal.date(byAdding: .month, value: -1, to: now) ?? now
        let samples: [TokenUsageRecord] = [
            TokenUsageRecord(timestamp: now, providerID: "nan_builders", providerName: "Nan Builders", model: "claude-sonnet-5-5", promptTokens: 18400, completionTokens: 9600),
            TokenUsageRecord(timestamp: now, providerID: "nan_builders", providerName: "Nan Builders", model: "deepseek-v4-flash", promptTokens: 32500, completionTokens: 14800),
            TokenUsageRecord(timestamp: now, providerID: "custom-ollama", providerName: "Ollama (propio)", model: "qwen3:32b", promptTokens: 14200, completionTokens: 8900),
            TokenUsageRecord(timestamp: now, providerID: "openai", providerName: "OpenAI", model: "gpt-6.2-sol", promptTokens: 9800, completionTokens: 5400),
            TokenUsageRecord(timestamp: lastMonth, providerID: "nan_builders", providerName: "Nan Builders", model: "claude-sonnet-5-5", promptTokens: 21000, completionTokens: 11200),
            TokenUsageRecord(timestamp: lastMonth, providerID: "anthropic", providerName: "Claude", model: "claude-sonnet-4-5", promptTokens: 12600, completionTokens: 7300)
        ]
        for s in samples { modelContext.insert(s) }
        try? modelContext.save()
    }

    private func seedShowcaseProjectsIfNeeded() {
        let existingProjects = (try? modelContext.fetch(FetchDescriptor<ProjectFolder>())) ?? []
        guard existingProjects.isEmpty else { return }

        let p1 = ProjectFolder(name: "Servidor Contabo", icon: "server.rack", colorHex: "#007AFF", systemPrompt: "Experto en Linux, Docker Compose y Nginx.")
        let p2 = ProjectFolder(name: "Apps iOS SwiftUI", icon: "laptopcomputer", colorHex: "#AF52DE", systemPrompt: "Código limpio en SwiftUI iOS 17+ y SwiftData.")
        let p3 = ProjectFolder(name: "Ideas y Guiones", icon: "sparkles", colorHex: "#FF9500", systemPrompt: "Redacción directa, clara y en español.")
        modelContext.insert(p1)
        modelContext.insert(p2)
        modelContext.insert(p3)

        let c1 = Conversation(title: "Docker Compose + Reverse Proxy", providerOverride: "nan_builders", modelOverride: "deepseek-v4-flash", isPinned: true, projectID: p1.id)
        let c2 = Conversation(title: "Migración ligera en SwiftData", providerOverride: "nan_builders", modelOverride: "claude-sonnet-5-5", projectID: p2.id)
        let c3 = Conversation(title: "Comparativa de modelos locales", providerOverride: "openai", modelOverride: "gpt-6.2-sol")
        modelContext.insert(c1)
        modelContext.insert(c2)
        modelContext.insert(c3)
        try? modelContext.save()
    }
#endif
}
