import Foundation
import SwiftData

enum MessageRole: String, Codable, Sendable {
    case user
    case assistant
    case system
}

@Model
final class Conversation {
    @Attribute(.unique) var id: UUID
    var title: String
    var createdAt: Date
    var updatedAt: Date
    var providerOverride: String?
    var modelOverride: String?
    var systemPromptOverride: String?
    var temperatureOverride: Double?
    var isPinned: Bool = false
    var a2uiEnabledOverride: Bool?
    var webSearchEnabledOverride: Bool?
    var projectID: UUID? = nil
    var activePresetID: UUID? = nil

    @Relationship(deleteRule: .cascade, inverse: \ChatMessage.conversation)
    var messages: [ChatMessage] = []

    init(
        id: UUID = UUID(),
        title: String = "Nueva conversación",
        createdAt: Date = .now,
        updatedAt: Date = .now,
        providerOverride: String? = nil,
        modelOverride: String? = nil,
        systemPromptOverride: String? = nil,
        temperatureOverride: Double? = nil,
        isPinned: Bool = false,
        a2uiEnabledOverride: Bool? = nil,
        webSearchEnabledOverride: Bool? = nil,
        projectID: UUID? = nil,
        activePresetID: UUID? = nil
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.providerOverride = providerOverride
        self.modelOverride = modelOverride
        self.systemPromptOverride = systemPromptOverride
        self.temperatureOverride = temperatureOverride
        self.isPinned = isPinned
        self.a2uiEnabledOverride = a2uiEnabledOverride
        self.webSearchEnabledOverride = webSearchEnabledOverride
        self.projectID = projectID
        self.activePresetID = activePresetID
    }

    var orderedMessages: [ChatMessage] {
        messages.sorted { lhs, rhs in
            if lhs.createdAt == rhs.createdAt {
                return lhs.id.uuidString < rhs.id.uuidString
            }
            return lhs.createdAt < rhs.createdAt
        }
    }

    var previewText: String {
        if let last = orderedMessages.last(where: { !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            return last.content
        }
        if orderedMessages.contains(where: { !$0.documents.isEmpty }) {
            return "Documento adjunto"
        }
        if orderedMessages.contains(where: { !$0.attachments.isEmpty }) {
            return "Imagen adjunta"
        }
        return "Sin mensajes"
    }

    func touch() {
        updatedAt = .now
    }
}

@Model
final class ChatMessage {
    @Attribute(.unique) var id: UUID
    var roleRaw: String
    var content: String
    var createdAt: Date
    var isStreaming: Bool
    var errorText: String?
    var reasoningContent: String?
    var webSourcesJSON: String?
    var promptTokens: Int? = nil
    var completionTokens: Int? = nil
    var conversation: Conversation?

    @Relationship(deleteRule: .cascade, inverse: \ImageAttachment.message)
    var attachments: [ImageAttachment] = []

    @Relationship(deleteRule: .cascade, inverse: \DocumentAttachment.message)
    var documents: [DocumentAttachment] = []

    init(
        id: UUID = UUID(),
        role: MessageRole,
        content: String = "",
        createdAt: Date = .now,
        isStreaming: Bool = false,
        errorText: String? = nil,
        reasoningContent: String? = nil,
        webSourcesJSON: String? = nil,
        promptTokens: Int? = nil,
        completionTokens: Int? = nil,
        conversation: Conversation? = nil
    ) {
        self.id = id
        self.roleRaw = role.rawValue
        self.content = content
        self.createdAt = createdAt
        self.isStreaming = isStreaming
        self.errorText = errorText
        self.reasoningContent = reasoningContent
        self.webSourcesJSON = webSourcesJSON
        self.promptTokens = promptTokens
        self.completionTokens = completionTokens
        self.conversation = conversation
    }

    var totalTokens: Int? {
        if promptTokens == nil && completionTokens == nil { return nil }
        return (promptTokens ?? 0) + (completionTokens ?? 0)
    }

    var webSources: [WebSource] {
        get {
            guard let webSourcesJSON, let data = webSourcesJSON.data(using: .utf8) else { return [] }
            return (try? JSONDecoder().decode([WebSource].self, from: data)) ?? []
        }
        set {
            if newValue.isEmpty {
                webSourcesJSON = nil
            } else if let data = try? JSONEncoder().encode(newValue) {
                webSourcesJSON = String(data: data, encoding: .utf8)
            }
        }
    }

    var role: MessageRole {
        get { MessageRole(rawValue: roleRaw) ?? .assistant }
        set { roleRaw = newValue.rawValue }
    }

    var orderedAttachments: [ImageAttachment] {
        attachments.sorted { $0.createdAt < $1.createdAt }
    }

    var orderedDocuments: [DocumentAttachment] {
        documents.sorted { $0.createdAt < $1.createdAt }
    }
}

@Model
final class ImageAttachment {
    @Attribute(.unique) var id: UUID
    @Attribute(.externalStorage) var jpegData: Data
    var createdAt: Date
    var message: ChatMessage?

    init(
        id: UUID = UUID(),
        jpegData: Data,
        createdAt: Date = .now,
        message: ChatMessage? = nil
    ) {
        self.id = id
        self.jpegData = jpegData
        self.createdAt = createdAt
        self.message = message
    }
}

@Model
final class DocumentAttachment {
    @Attribute(.unique) var id: UUID
    var filename: String
    var fileExtension: String
    var pageCount: Int?
    var characterCount: Int
    var extractedText: String
    var wasTruncated: Bool
    var createdAt: Date
    var message: ChatMessage?

    init(
        id: UUID = UUID(),
        filename: String,
        fileExtension: String,
        pageCount: Int? = nil,
        characterCount: Int,
        extractedText: String,
        wasTruncated: Bool = false,
        createdAt: Date = .now,
        message: ChatMessage? = nil
    ) {
        self.id = id
        self.filename = filename
        self.fileExtension = fileExtension
        self.pageCount = pageCount
        self.characterCount = characterCount
        self.extractedText = extractedText
        self.wasTruncated = wasTruncated
        self.createdAt = createdAt
        self.message = message
    }

    convenience init(extracted: ExtractedDocument, message: ChatMessage? = nil) {
        self.init(
            id: extracted.id,
            filename: extracted.filename,
            fileExtension: extracted.fileExtension,
            pageCount: extracted.pageCount,
            characterCount: extracted.characterCount,
            extractedText: extracted.extractedText,
            wasTruncated: extracted.wasTruncated,
            message: message
        )
    }

    var promptBlock: String {
        DocumentTextProcessor.wrapForPrompt(filename: filename, text: extractedText)
    }
}

enum ConversationMaintenance {
    static func repairInterruptedStreams(in context: ModelContext) {
        let descriptor = FetchDescriptor<ChatMessage>()
        guard let messages = try? context.fetch(descriptor) else { return }
        var changed = false
        for message in messages where message.isStreaming {
            message.isStreaming = false
            if message.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                message.errorText = "La generación se interrumpió al cerrar la app."
            }
            changed = true
        }
        if changed {
            try? context.save()
        }
    }
}


struct ProjectReferenceDocument: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var filename: String
    var fileExtension: String
    var pageCount: Int?
    var characterCount: Int
    var extractedText: String
    var wasTruncated: Bool

    init(
        id: UUID = UUID(),
        filename: String,
        fileExtension: String,
        pageCount: Int? = nil,
        characterCount: Int,
        extractedText: String,
        wasTruncated: Bool = false
    ) {
        self.id = id
        self.filename = filename
        self.fileExtension = fileExtension
        self.pageCount = pageCount
        self.characterCount = characterCount
        self.extractedText = extractedText
        self.wasTruncated = wasTruncated
    }

    init(from extracted: ExtractedDocument) {
        self.id = extracted.id
        self.filename = extracted.filename
        self.fileExtension = extracted.fileExtension
        self.pageCount = extracted.pageCount
        self.characterCount = extracted.characterCount
        self.extractedText = extracted.extractedText
        self.wasTruncated = extracted.wasTruncated
    }

    var promptBlock: String {
        DocumentTextProcessor.wrapForPrompt(filename: filename, text: extractedText)
    }
}

@Model
final class ProjectFolder {
    @Attribute(.unique) var id: UUID
    var name: String
    var icon: String
    var colorHex: String
    var systemPrompt: String
    var referenceDocsJSON: String?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        icon: String = "folder.fill",
        colorHex: String = "#007AFF",
        systemPrompt: String = "",
        referenceDocsJSON: String? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.systemPrompt = systemPrompt
        self.referenceDocsJSON = referenceDocsJSON
        self.createdAt = createdAt
    }

    var referenceDocs: [ProjectReferenceDocument] {
        get {
            guard let referenceDocsJSON, let data = referenceDocsJSON.data(using: .utf8) else { return [] }
            return (try? JSONDecoder().decode([ProjectReferenceDocument].self, from: data)) ?? []
        }
        set {
            if newValue.isEmpty {
                referenceDocsJSON = nil
            } else if let data = try? JSONEncoder().encode(newValue) {
                referenceDocsJSON = String(data: data, encoding: .utf8)
            }
        }
    }
}

@Model
final class MemoryItem {
    @Attribute(.unique) var id: UUID
    var content: String
    var category: String
    var createdAt: Date
    var isEnabled: Bool

    init(
        id: UUID = UUID(),
        content: String,
        category: String = "General",
        createdAt: Date = .now,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.content = content
        self.category = category
        self.createdAt = createdAt
        self.isEnabled = isEnabled
    }
}

@Model
final class TokenUsageRecord {
    @Attribute(.unique) var id: UUID
    var timestamp: Date
    var providerID: String
    var providerName: String
    var model: String
    var promptTokens: Int
    var completionTokens: Int
    var totalTokens: Int
    var isEstimated: Bool
    var conversationID: UUID?

    init(
        id: UUID = UUID(),
        timestamp: Date = .now,
        providerID: String,
        providerName: String,
        model: String,
        promptTokens: Int,
        completionTokens: Int,
        totalTokens: Int? = nil,
        isEstimated: Bool = false,
        conversationID: UUID? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.providerID = providerID
        self.providerName = providerName
        self.model = model
        self.promptTokens = promptTokens
        self.completionTokens = completionTokens
        self.totalTokens = totalTokens ?? (promptTokens + completionTokens)
        self.isEstimated = isEstimated
        self.conversationID = conversationID
    }
}

enum ConversationBrancher {
    @MainActor
    static func branch(
        conversation original: Conversation,
        upTo targetMessage: ChatMessage,
        in context: ModelContext
    ) -> Conversation? {
        let ordered = original.orderedMessages
        guard let targetIndex = ordered.firstIndex(where: { $0.id == targetMessage.id }) else {
            return nil
        }

        let branched = Conversation(
            title: "\(original.title) (rama)",
            createdAt: .now,
            updatedAt: .now,
            providerOverride: original.providerOverride,
            modelOverride: original.modelOverride,
            systemPromptOverride: original.systemPromptOverride,
            temperatureOverride: original.temperatureOverride,
            isPinned: false,
            a2uiEnabledOverride: original.a2uiEnabledOverride,
            webSearchEnabledOverride: original.webSearchEnabledOverride,
            projectID: original.projectID,
            activePresetID: original.activePresetID
        )
        context.insert(branched)

        for source in ordered[...targetIndex] {
            let copied = ChatMessage(
                role: source.role,
                content: source.content,
                createdAt: source.createdAt,
                isStreaming: false,
                errorText: source.errorText,
                reasoningContent: source.reasoningContent,
                webSourcesJSON: source.webSourcesJSON,
                promptTokens: source.promptTokens,
                completionTokens: source.completionTokens,
                conversation: branched
            )
            context.insert(copied)
            branched.messages.append(copied)

            for img in source.orderedAttachments {
                let copiedImg = ImageAttachment(
                    jpegData: img.jpegData,
                    createdAt: img.createdAt,
                    message: copied
                )
                context.insert(copiedImg)
                copied.attachments.append(copiedImg)
            }

            for doc in source.orderedDocuments {
                let copiedDoc = DocumentAttachment(
                    filename: doc.filename,
                    fileExtension: doc.fileExtension,
                    pageCount: doc.pageCount,
                    characterCount: doc.characterCount,
                    extractedText: doc.extractedText,
                    wasTruncated: doc.wasTruncated,
                    createdAt: doc.createdAt,
                    message: copied
                )
                context.insert(copiedDoc)
                copied.documents.append(copiedDoc)
            }
        }

        try? context.save()
        return branched
    }
}
