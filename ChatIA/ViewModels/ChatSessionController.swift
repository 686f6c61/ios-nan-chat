import Foundation
import Observation
import SwiftData
import UIKit

struct PendingAttachment: Identifiable, Equatable {
    let id: UUID
    let jpegData: Data

    init(id: UUID = UUID(), jpegData: Data) {
        self.id = id
        self.jpegData = jpegData
    }

    var image: UIImage? {
        UIImage(data: jpegData)
    }
}

@MainActor
@Observable
final class ChatSessionController {
    var draft = ""
    var pendingAttachments: [PendingAttachment] = []
    var pendingDocuments: [ExtractedDocument] = []
    var isStreaming = false
    var activeToolStatus: String?
    var bannerError: String?
    var showChatSettings = false
    var showCamera = false
    var showPhotoPicker = false
    var showDocumentPicker = false
    var editingMessageID: UUID?
    var editingDraft = ""
    var exportMarkdown: String?
    var exportFilename = "conversacion.md"

    private var streamTask: Task<Void, Never>?
    private let client: ChatAPIClient
    let dictation = SpeechDictationService()
    let playback = SpeechPlaybackService()

    init(client: ChatAPIClient = ChatAPIClient()) {
        self.client = client
    }

    var canSend: Bool {
        let hasText = !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return (hasText || !pendingAttachments.isEmpty || !pendingDocuments.isEmpty) && !isStreaming
    }

    func addJPEG(_ data: Data) {
        pendingAttachments.append(PendingAttachment(jpegData: data))
    }

    func removeAttachment(_ id: UUID) {
        pendingAttachments.removeAll { $0.id == id }
    }

    func addDocument(_ document: ExtractedDocument) {
        pendingDocuments.append(document)
    }

    func removeDocument(_ id: UUID) {
        pendingDocuments.removeAll { $0.id == id }
    }

    func importDocuments(from urls: [URL]) {
        for url in urls {
            do {
                addDocument(try DocumentAttachmentService.extract(from: url))
            } catch {
                bannerError = error.localizedDescription
            }
        }
    }

    func send(conversation: Conversation, settings: SettingsStore, context: ModelContext) {
        guard canSend else { return }
        bannerError = nil

        if settings.requiresAPIKey(for: conversation) && settings.resolvedAPIKey(for: conversation).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            bannerError = APIClientError.missingAPIKey.errorDescription
            return
        }

        dictation.stop()
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let images = pendingAttachments.map(\.jpegData)
        let documents = pendingDocuments
        draft = ""
        pendingAttachments = []
        pendingDocuments = []

        let isFirstUserMessage = conversation.orderedMessages.allSatisfy { $0.role != .user }
        let userMessage = ChatMessage(role: .user, content: text, conversation: conversation)
        context.insert(userMessage)
        conversation.messages.append(userMessage)

        for jpeg in images {
            let attachment = ImageAttachment(jpegData: jpeg, message: userMessage)
            context.insert(attachment)
            userMessage.attachments.append(attachment)
        }

        for document in documents {
            let stored = DocumentAttachment(extracted: document, message: userMessage)
            context.insert(stored)
            userMessage.documents.append(stored)
        }

        if isFirstUserMessage {
            conversation.title = ChatTitle.make(
                from: text,
                hasImages: !images.isEmpty,
                hasDocuments: !documents.isEmpty
            )
        }
        conversation.touch()
        try? context.save()

        startAssistantStream(conversation: conversation, settings: settings, context: context)
    }

    func regenerate(
        message: ChatMessage,
        conversation: Conversation,
        settings: SettingsStore,
        context: ModelContext
    ) {
        guard !isStreaming, message.role == .assistant else { return }
        bannerError = nil

        if settings.requiresAPIKey(for: conversation) && settings.resolvedAPIKey(for: conversation).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            bannerError = APIClientError.missingAPIKey.errorDescription
            return
        }

        let ordered = conversation.orderedMessages
        guard let index = ordered.firstIndex(where: { $0.id == message.id }) else { return }
        let precedingUser = ordered[..<index].last(where: { $0.role == .user })
        guard precedingUser != nil else { return }

        for item in ordered[index...] {
            context.delete(item)
        }
        conversation.touch()
        try? context.save()

        startAssistantStream(conversation: conversation, settings: settings, context: context)
    }

    func beginEditing(_ message: ChatMessage) {
        guard message.role == .user, !isStreaming else { return }
        editingMessageID = message.id
        editingDraft = message.content
    }

    func cancelEditing() {
        editingMessageID = nil
        editingDraft = ""
    }

    func confirmEdit(conversation: Conversation, settings: SettingsStore, context: ModelContext) {
        guard let editingMessageID,
              let message = conversation.orderedMessages.first(where: { $0.id == editingMessageID }),
              message.role == .user else {
            cancelEditing()
            return
        }

        if settings.requiresAPIKey(for: conversation) && settings.resolvedAPIKey(for: conversation).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            bannerError = APIClientError.missingAPIKey.errorDescription
            return
        }

        let trimmed = editingDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty && message.attachments.isEmpty && message.documents.isEmpty {
            bannerError = "El mensaje no puede quedar vacío."
            return
        }

        message.content = trimmed
        let ordered = conversation.orderedMessages
        if let index = ordered.firstIndex(where: { $0.id == message.id }) {
            for item in ordered[(index + 1)...] {
                context.delete(item)
            }
        }
        conversation.touch()
        try? context.save()
        cancelEditing()
        startAssistantStream(conversation: conversation, settings: settings, context: context)
    }

    func sendA2UIAction(
        text: String,
        conversation: Conversation,
        settings: SettingsStore,
        context: ModelContext
    ) {
        guard !isStreaming else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        bannerError = nil

        if settings.requiresAPIKey(for: conversation) && settings.resolvedAPIKey(for: conversation).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            bannerError = APIClientError.missingAPIKey.errorDescription
            return
        }

        let userMessage = ChatMessage(role: .user, content: trimmed, conversation: conversation)
        context.insert(userMessage)
        conversation.messages.append(userMessage)
        conversation.touch()
        try? context.save()

        startAssistantStream(conversation: conversation, settings: settings, context: context)
    }

    func insertA2UIDemo(conversation: Conversation, context: ModelContext) {
        guard !isStreaming else { return }
        conversation.a2uiEnabledOverride = true
        let userMsg = ChatMessage(role: .user, content: A2UIPromptBuilder.demoUserPrompt, conversation: conversation)
        let assistantMsg = ChatMessage(role: .assistant, content: A2UIPromptBuilder.demoAssistantMessage, conversation: conversation)
        context.insert(userMsg)
        context.insert(assistantMsg)
        conversation.messages.append(userMsg)
        conversation.messages.append(assistantMsg)
        if conversation.title == "Nueva conversación" {
            conversation.title = "Demo A2UI v1.0"
        }
        conversation.touch()
        try? context.save()
    }

    func stop() {
        streamTask?.cancel()
        streamTask = nil
        isStreaming = false
        activeToolStatus = nil
        dictation.stop()
    }

    func copy(_ text: String) {
        UIPasteboard.general.string = text
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func prepareExport(conversation: Conversation, settings: SettingsStore) {
        let profile = settings.resolvedProvider(for: conversation)
        let messages = conversation.orderedMessages.map { message in
            ExportMessage(
                role: message.role,
                content: message.content,
                reasoning: message.reasoningContent,
                documentNames: message.orderedDocuments.map(\.filename),
                imageCount: message.attachments.count
            )
        }
        exportMarkdown = ConversationMarkdownExporter.export(
            title: conversation.title,
            providerName: profile.displayName,
            model: settings.resolvedModel(for: conversation),
            date: conversation.updatedAt,
            messages: messages
        )
        let safeTitle = conversation.title
            .replacingOccurrences(of: "/", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        exportFilename = (safeTitle.isEmpty ? "conversacion" : safeTitle) + ".md"
    }

    func toggleDictation() {
        if dictation.isRecording {
            dictation.stop()
            return
        }
        dictation.start(existingText: draft) { [weak self] text in
            self?.draft = text
        } onError: { [weak self] message in
            self?.bannerError = message
        }
    }

    private func startAssistantStream(
        conversation: Conversation,
        settings: SettingsStore,
        context: ModelContext
    ) {
        let assistant = ChatMessage(role: .assistant, content: "", isStreaming: true, conversation: conversation)
        context.insert(assistant)
        conversation.messages.append(assistant)
        conversation.touch()
        try? context.save()

        let turns = makeTurns(from: conversation)
        let profile = settings.resolvedProvider(for: conversation)
        let model = settings.resolvedModel(for: conversation)
        let project: ProjectFolder? = {
            guard let pid = conversation.projectID else { return nil }
            let desc = FetchDescriptor<ProjectFolder>(predicate: #Predicate { $0.id == pid })
            return try? context.fetch(desc).first
        }()
        let memories: [MemoryItem] = (try? context.fetch(FetchDescriptor<MemoryItem>())) ?? []
        let systemPrompt = settings.resolvedSystemPrompt(
            for: conversation,
            project: project,
            memories: memories,
            includeMemory: true
        )
        let temperature = settings.resolvedTemperature(for: conversation)
        let baseURL = settings.resolvedBaseURL(for: conversation)
        let apiKey = settings.resolvedAPIKey(for: conversation)
        let webSearch = settings.webSearchConfig(for: conversation)
        let promptCharEstimate = systemPrompt.count + turns.reduce(0) { $0 + $1.composedText.count }
        activeToolStatus = nil

        isStreaming = true
        let notifyEnabled = settings.notifyOnCompletion
        let notifyOnlyBg = settings.notifyOnlyInBackground
        let notifySound = settings.notifySoundEnabled
        let convTitle = conversation.title

        streamTask = Task { [weak self] in
            guard let self else { return }
            var bgTaskID: UIBackgroundTaskIdentifier = .invalid
            bgTaskID = UIApplication.shared.beginBackgroundTask(withName: "ChatIA.StreamResponse") {
                if bgTaskID != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTaskID)
                    bgTaskID = .invalid
                }
            }
            defer {
                if bgTaskID != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTaskID)
                    bgTaskID = .invalid
                }
            }
            var rawText = ""
            var streamedReasoning = ""
            var capturedPromptTokens = 0
            var capturedCompletionTokens = 0
            var sawRealUsage = false
            do {
                var collectedSources: [WebSource] = []
                var seenSourceURLs = Set<String>()
                let stream = self.client.streamChat(
                    profile: profile,
                    baseURL: baseURL,
                    apiKey: apiKey,
                    model: model,
                    systemPrompt: systemPrompt,
                    temperature: temperature,
                    turns: turns,
                    webSearch: webSearch
                )
                for try await event in stream {
                    if Task.isCancelled { break }
                    switch event {
                    case .text(let delta):
                        self.activeToolStatus = nil
                        rawText += delta
                    case .reasoning(let delta):
                        streamedReasoning += delta
                    case .toolStatus(let status):
                        self.activeToolStatus = status
                    case .webSources(let newSources):
                        var added = false
                        for src in newSources where seenSourceURLs.insert(src.url).inserted {
                            collectedSources.append(src)
                            added = true
                        }
                        if added {
                            assistant.webSources = collectedSources
                        }
                    case .usage(let usage):
                        capturedPromptTokens += usage.promptTokens
                        capturedCompletionTokens += usage.completionTokens
                        sawRealUsage = true
                    case .resetContent:
                        rawText = ""
                        assistant.content = ""
                    }
                    let split = ThinkTagSplitter.split(rawText)
                    assistant.content = split.visible
                    assistant.reasoningContent = Self.combinedReasoning(streamedReasoning, split.reasoning)
                    conversation.touch()
                }

                let split = ThinkTagSplitter.split(rawText)
                assistant.content = split.visible
                assistant.reasoningContent = Self.combinedReasoning(streamedReasoning, split.reasoning)
                assistant.isStreaming = false
                if assistant.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && (assistant.reasoningContent ?? "").isEmpty
                    && !Task.isCancelled {
                    assistant.errorText = "El modelo no devolvió texto."
                } else if !Task.isCancelled {
                    let finalUsage: TokenUsage
                    if sawRealUsage && (capturedPromptTokens > 0 || capturedCompletionTokens > 0) {
                        finalUsage = TokenUsage(
                            promptTokens: capturedPromptTokens,
                            completionTokens: capturedCompletionTokens,
                            isEstimated: false
                        )
                    } else {
                        finalUsage = TokenUsage.estimate(
                            promptChars: promptCharEstimate,
                            completionChars: rawText.count + streamedReasoning.count
                        )
                    }
                    assistant.promptTokens = finalUsage.promptTokens
                    assistant.completionTokens = finalUsage.completionTokens
                    let record = TokenUsageRecord(
                        providerID: profile.id.rawValue,
                        providerName: profile.displayName,
                        model: model,
                        promptTokens: finalUsage.promptTokens,
                        completionTokens: finalUsage.completionTokens,
                        totalTokens: finalUsage.totalTokens,
                        isEstimated: finalUsage.isEstimated,
                        conversationID: conversation.id
                    )
                    context.insert(record)
                    if notifyEnabled && !assistant.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        NotificationService.scheduleResponseReady(
                            conversationTitle: convTitle,
                            previewText: assistant.content,
                            onlyInBackground: notifyOnlyBg,
                            soundEnabled: notifySound
                        )
                    }
                }
                conversation.touch()
                try? context.save()
            } catch {
                assistant.isStreaming = false
                let cancelled = error is CancellationError
                    || (error as? APIClientError) == .cancelled
                    || (error as? URLError)?.code == .cancelled
                    || Task.isCancelled
                if !cancelled {
                    if assistant.content.isEmpty && (assistant.reasoningContent ?? "").isEmpty {
                        assistant.errorText = UserFacingError.message(for: error)
                    } else {
                        self.bannerError = UserFacingError.message(for: error)
                    }
                }
                conversation.touch()
                try? context.save()
            }

            self.activeToolStatus = nil
            self.isStreaming = false
            self.streamTask = nil
        }
    }

    private func makeTurns(from conversation: Conversation) -> [ChatTurn] {
        conversation.orderedMessages.compactMap { message in
            if message.role == .assistant && message.content.isEmpty && message.errorText != nil {
                return nil
            }
            if message.isStreaming {
                return nil
            }
            let images = message.orderedAttachments.map { $0.jpegData.base64EncodedString() }
            let documents = message.orderedDocuments.map(\.promptBlock)
            return ChatTurn(
                role: ChatTurn.Role(rawValue: message.role.rawValue) ?? .user,
                text: message.content,
                imageJPEGBase64: images,
                documentBlocks: documents
            )
        }
    }

    private static func combinedReasoning(_ streamed: String, _ tagged: String) -> String? {
        let parts = [streamed, tagged]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if parts.isEmpty { return nil }
        return parts.joined(separator: "\n\n")
    }
}
