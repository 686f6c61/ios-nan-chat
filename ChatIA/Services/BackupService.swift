import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ChatIABackup: Codable, Equatable, Sendable {
    static let currentVersion = 1

    struct ProjectBackup: Codable, Equatable, Sendable {
        var id: UUID
        var name: String
        var icon: String
        var colorHex: String
        var systemPrompt: String
        var referenceDocs: [ProjectReferenceDocument]
        var createdAt: Date
    }

    struct DocumentBackup: Codable, Equatable, Sendable {
        var id: UUID
        var filename: String
        var fileExtension: String
        var pageCount: Int?
        var characterCount: Int
        var extractedText: String
        var wasTruncated: Bool
        var createdAt: Date
    }

    struct MessageBackup: Codable, Equatable, Sendable {
        var id: UUID
        var role: MessageRole
        var content: String
        var createdAt: Date
        var reasoningContent: String?
        var webSourcesJSON: String?
        var promptTokens: Int?
        var completionTokens: Int?
        var documents: [DocumentBackup]
    }

    struct ConversationBackup: Codable, Equatable, Sendable {
        var id: UUID
        var title: String
        var createdAt: Date
        var updatedAt: Date
        var providerOverride: String?
        var modelOverride: String?
        var systemPromptOverride: String?
        var temperatureOverride: Double?
        var isPinned: Bool
        var a2uiEnabledOverride: Bool?
        var webSearchEnabledOverride: Bool?
        var projectID: UUID?
        var activePresetID: UUID? = nil
        var messages: [MessageBackup]
    }

    struct MemoryBackup: Codable, Equatable, Sendable {
        var id: UUID
        var content: String
        var category: String
        var createdAt: Date
        var isEnabled: Bool
    }

    struct CustomProviderBackup: Codable, Equatable, Sendable {
        var id: String
        var name: String
        var format: APIFormat
        var baseURL: String
        var defaultModel: String
        var models: [String]
        var authOptional: Bool

        init(from stored: StoredCustomProvider) {
            self.id = stored.id
            self.name = stored.name
            self.format = stored.format
            self.baseURL = stored.baseURL
            self.defaultModel = stored.defaultModel
            self.models = stored.models
            self.authOptional = stored.apiKeyOptional
        }

        func asStored() -> StoredCustomProvider {
            StoredCustomProvider(
                id: id,
                name: name,
                format: format,
                baseURL: baseURL,
                defaultModel: defaultModel,
                models: models,
                apiKeyOptional: authOptional
            )
        }
    }

    /// Non-secret preferences ONLY. Never includes API keys or Keychain values.
    struct PreferencesBackup: Codable, Equatable, Sendable {
        var appearanceMode: AppAppearanceMode
        var chatFontScale: ChatFontScale
        var writingStyle: WritingStyleConfig
        var defaultSystemPrompt: String
        var defaultTemperature: Double
        var defaultA2UIEnabled: Bool
        var webSearchEnabledByDefault: Bool
        var webSearchEngine: WebSearchEngine
        var webSearchMaxResults: Int
        var memoryEnabled: Bool
        var voiceSilenceDelay: Double
        var voiceSpeechRate: Double
        var voiceAutoListen: Bool
        var notifyOnCompletion: Bool
        var notifyOnlyInBackground: Bool
        var notifySoundEnabled: Bool
        var appSwitcherPrivacyEnabled: Bool? = nil
        var hiddenModelsByProvider: [String: [String]]? = nil
        var customProviders: [CustomProviderBackup]? = nil
    }

    var version: Int = ChatIABackup.currentVersion
    var exportedAt: Date = .now
    var projects: [ProjectBackup]
    var conversations: [ConversationBackup]
    var memories: [MemoryBackup]
    var promptPresets: [PromptPreset]
    var preferences: PreferencesBackup
}

struct BackupImportSummary: Equatable, Sendable {
    var projectsAdded: Int = 0
    var conversationsAdded: Int = 0
    var messagesAdded: Int = 0
    var memoriesAdded: Int = 0
    var presetsAdded: Int = 0

    var descriptionText: String {
        "Proyectos: +\(projectsAdded) · Chats: +\(conversationsAdded) (\(messagesAdded) mensajes) · Recuerdos: +\(memoriesAdded) · Presets: +\(presetsAdded). Preferencias restauradas."
    }
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum BackupService {
    static func defaultFilename(referenceDate: Date = .now) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return "nan-chat-backup-\(formatter.string(from: referenceDate)).json"
    }

    @MainActor
    static func exportBackup(context: ModelContext, settings: SettingsStore) -> ChatIABackup {
        let projects = (try? context.fetch(FetchDescriptor<ProjectFolder>())) ?? []
        let conversations = (try? context.fetch(FetchDescriptor<Conversation>())) ?? []
        let memories = (try? context.fetch(FetchDescriptor<MemoryItem>())) ?? []

        let projectBackups = projects.map { project in
            ChatIABackup.ProjectBackup(
                id: project.id,
                name: project.name,
                icon: project.icon,
                colorHex: project.colorHex,
                systemPrompt: project.systemPrompt,
                referenceDocs: project.referenceDocs,
                createdAt: project.createdAt
            )
        }

        let conversationBackups = conversations.map { conv in
            let messageBackups = conv.orderedMessages.map { msg in
                let docs = msg.orderedDocuments.map { doc in
                    ChatIABackup.DocumentBackup(
                        id: doc.id,
                        filename: doc.filename,
                        fileExtension: doc.fileExtension,
                        pageCount: doc.pageCount,
                        characterCount: doc.characterCount,
                        extractedText: doc.extractedText,
                        wasTruncated: doc.wasTruncated,
                        createdAt: doc.createdAt
                    )
                }
                return ChatIABackup.MessageBackup(
                    id: msg.id,
                    role: msg.role,
                    content: msg.content,
                    createdAt: msg.createdAt,
                    reasoningContent: msg.reasoningContent,
                    webSourcesJSON: msg.webSourcesJSON,
                    promptTokens: msg.promptTokens,
                    completionTokens: msg.completionTokens,
                    documents: docs
                )
            }
            return ChatIABackup.ConversationBackup(
                id: conv.id,
                title: conv.title,
                createdAt: conv.createdAt,
                updatedAt: conv.updatedAt,
                providerOverride: conv.providerOverride,
                modelOverride: conv.modelOverride,
                systemPromptOverride: conv.systemPromptOverride,
                temperatureOverride: conv.temperatureOverride,
                isPinned: conv.isPinned,
                a2uiEnabledOverride: conv.a2uiEnabledOverride,
                webSearchEnabledOverride: conv.webSearchEnabledOverride,
                projectID: conv.projectID,
                activePresetID: conv.activePresetID,
                messages: messageBackups
            )
        }

        let memoryBackups = memories.map { item in
            ChatIABackup.MemoryBackup(
                id: item.id,
                content: item.content,
                category: item.category,
                createdAt: item.createdAt,
                isEnabled: item.isEnabled
            )
        }

        let prefs = ChatIABackup.PreferencesBackup(
            appearanceMode: settings.appearanceMode,
            chatFontScale: settings.chatFontScale,
            writingStyle: settings.writingStyle,
            defaultSystemPrompt: settings.defaultSystemPrompt,
            defaultTemperature: settings.defaultTemperature,
            defaultA2UIEnabled: settings.defaultA2UIEnabled,
            webSearchEnabledByDefault: settings.webSearchEnabledByDefault,
            webSearchEngine: settings.webSearchEngine,
            webSearchMaxResults: settings.webSearchMaxResults,
            memoryEnabled: settings.memoryEnabled,
            voiceSilenceDelay: settings.voiceSilenceDelay,
            voiceSpeechRate: settings.voiceSpeechRate,
            voiceAutoListen: settings.voiceAutoListen,
            notifyOnCompletion: settings.notifyOnCompletion,
            notifyOnlyInBackground: settings.notifyOnlyInBackground,
            notifySoundEnabled: settings.notifySoundEnabled,
            appSwitcherPrivacyEnabled: settings.appSwitcherPrivacyEnabled,
            hiddenModelsByProvider: settings.hiddenModelsByProvider.mapValues { Array($0).sorted() },
            customProviders: settings.customProviders.map(ChatIABackup.CustomProviderBackup.init(from:))
        )

        return ChatIABackup(
            version: ChatIABackup.currentVersion,
            exportedAt: .now,
            projects: projectBackups,
            conversations: conversationBackups,
            memories: memoryBackups,
            promptPresets: settings.promptPresets,
            preferences: prefs
        )
    }

    static func encode(_ backup: ChatIABackup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(backup)
    }

    static func decode(_ data: Data) throws -> ChatIABackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ChatIABackup.self, from: data)
    }

    @MainActor
    static func importBackup(
        _ backup: ChatIABackup,
        into context: ModelContext,
        settings: SettingsStore
    ) throws -> BackupImportSummary {
        var summary = BackupImportSummary()

        let existingProjects = (try? context.fetch(FetchDescriptor<ProjectFolder>())) ?? []
        var projectIDs = Set(existingProjects.map(\.id))
        for item in backup.projects where projectIDs.insert(item.id).inserted {
            let folder = ProjectFolder(
                id: item.id,
                name: item.name,
                icon: item.icon,
                colorHex: item.colorHex,
                systemPrompt: item.systemPrompt,
                createdAt: item.createdAt
            )
            folder.referenceDocs = item.referenceDocs
            context.insert(folder)
            summary.projectsAdded += 1
        }

        let existingConversations = (try? context.fetch(FetchDescriptor<Conversation>())) ?? []
        let existingMessages = (try? context.fetch(FetchDescriptor<ChatMessage>())) ?? []
        var convIDs = Set(existingConversations.map(\.id))
        var msgIDs = Set(existingMessages.map(\.id))

        for item in backup.conversations where convIDs.insert(item.id).inserted {
            let conv = Conversation(
                id: item.id,
                title: item.title,
                createdAt: item.createdAt,
                updatedAt: item.updatedAt,
                providerOverride: item.providerOverride,
                modelOverride: item.modelOverride,
                systemPromptOverride: item.systemPromptOverride,
                temperatureOverride: item.temperatureOverride,
                isPinned: item.isPinned,
                a2uiEnabledOverride: item.a2uiEnabledOverride,
                webSearchEnabledOverride: item.webSearchEnabledOverride,
                projectID: item.projectID,
                activePresetID: item.activePresetID
            )
            context.insert(conv)
            summary.conversationsAdded += 1

            for msgItem in item.messages where msgIDs.insert(msgItem.id).inserted {
                let msg = ChatMessage(
                    id: msgItem.id,
                    role: msgItem.role,
                    content: msgItem.content,
                    createdAt: msgItem.createdAt,
                    isStreaming: false,
                    reasoningContent: msgItem.reasoningContent,
                    webSourcesJSON: msgItem.webSourcesJSON,
                    promptTokens: msgItem.promptTokens,
                    completionTokens: msgItem.completionTokens,
                    conversation: conv
                )
                context.insert(msg)
                conv.messages.append(msg)
                summary.messagesAdded += 1

                for docItem in msgItem.documents {
                    let doc = DocumentAttachment(
                        id: docItem.id,
                        filename: docItem.filename,
                        fileExtension: docItem.fileExtension,
                        pageCount: docItem.pageCount,
                        characterCount: docItem.characterCount,
                        extractedText: docItem.extractedText,
                        wasTruncated: docItem.wasTruncated,
                        createdAt: docItem.createdAt,
                        message: msg
                    )
                    context.insert(doc)
                    msg.documents.append(doc)
                }
            }
        }

        let existingMemories = (try? context.fetch(FetchDescriptor<MemoryItem>())) ?? []
        var memoryIDs = Set(existingMemories.map(\.id))
        for item in backup.memories where memoryIDs.insert(item.id).inserted {
            let mem = MemoryItem(
                id: item.id,
                content: item.content,
                category: item.category,
                createdAt: item.createdAt,
                isEnabled: item.isEnabled
            )
            context.insert(mem)
            summary.memoriesAdded += 1
        }

        // Merge editable presets by UUID
        var existingPresetIDs = Set(settings.promptPresets.map(\.id))
        var mergedPresets = settings.promptPresets
        for preset in backup.promptPresets {
            if existingPresetIDs.insert(preset.id).inserted {
                mergedPresets.append(preset)
                summary.presetsAdded += 1
            } else if let idx = mergedPresets.firstIndex(where: { $0.id == preset.id }) {
                mergedPresets[idx] = preset
            }
        }
        settings.promptPresets = mergedPresets

        // Restore non-secret preferences
        let prefs = backup.preferences
        settings.appearanceMode = prefs.appearanceMode
        settings.chatFontScale = prefs.chatFontScale
        settings.writingStyle = prefs.writingStyle
        settings.defaultSystemPrompt = prefs.defaultSystemPrompt
        settings.defaultTemperature = prefs.defaultTemperature
        settings.defaultA2UIEnabled = prefs.defaultA2UIEnabled
        settings.webSearchEnabledByDefault = prefs.webSearchEnabledByDefault
        settings.webSearchEngine = prefs.webSearchEngine
        settings.webSearchMaxResults = prefs.webSearchMaxResults
        settings.memoryEnabled = prefs.memoryEnabled
        settings.voiceSilenceDelay = prefs.voiceSilenceDelay
        settings.voiceSpeechRate = prefs.voiceSpeechRate
        settings.voiceAutoListen = prefs.voiceAutoListen
        settings.notifyOnCompletion = prefs.notifyOnCompletion
        settings.notifyOnlyInBackground = prefs.notifyOnlyInBackground
        settings.notifySoundEnabled = prefs.notifySoundEnabled
        if let appSwitcher = prefs.appSwitcherPrivacyEnabled {
            settings.appSwitcherPrivacyEnabled = appSwitcher
        }
        if let hidden = prefs.hiddenModelsByProvider {
            settings.hiddenModelsByProvider = hidden.mapValues { Set($0) }
        }
        if let importedCustom = prefs.customProviders {
            var existingCustomIDs = Set(settings.customProviders.map(\.id))
            for custom in importedCustom where existingCustomIDs.insert(custom.id).inserted {
                settings.customProviders.append(custom.asStored())
            }
        }

        try context.save()
        return summary
    }
}
