import Foundation
import SwiftData
import XCTest
@testable import ChatIA

final class PolishPackTests: XCTestCase {

    // MARK: - 1. Web Search Compaction & Cross-Round Deduplication

    func testWebSearchCompactSnippetAndDedup() {
        let longSnippet = String(repeating: "Dato relevante sobre Sevilla. ", count: 20)
        let compact = WebSearchService.compactSnippet(longSnippet, maxChars: 220)
        XCTAssertLessThanOrEqual(compact.count, 222)
        XCTAssertTrue(compact.hasSuffix("…"))

        let s1 = WebSource(title: "Noticia 1", url: "https://example.com/a", snippet: "Resumen A")
        let s2 = WebSource(title: "Noticia 2", url: "https://example.com/b", snippet: "Resumen B")
        let s1Dup = WebSource(title: "Noticia 1 duplicada", url: "https://EXAMPLE.COM/a", snippet: "Otro resumen")

        let round1 = WebSearchService.formatCompactSearchOutput(
            query: "sevilla",
            sources: [s1, s2, s1Dup],
            excludingURLs: []
        )
        XCTAssertEqual(round1.newSources.count, 2)
        XCTAssertTrue(round1.output.contains("Noticia 1"))
        XCTAssertTrue(round1.output.contains("Noticia 2"))

        let seen = Set(round1.newSources.map { $0.url.lowercased() })
        let round2 = WebSearchService.formatCompactSearchOutput(
            query: "sevilla",
            sources: [s1, s2],
            excludingURLs: seen
        )
        XCTAssertTrue(round2.newSources.isEmpty)
        XCTAssertTrue(round2.output.contains("rondas anteriores"))
    }

    // MARK: - 2. Voice Mode Speech Cleaning & Sentence Splitting

    func testMarkdownSpeechStripperCleansThinkAndA2UIAndSplitsSentences() {
        let raw = """
        <think>Razonamiento interno que no debe leerse.</think>
        ## Titular **importante**
        Hola mundo. ¿Cómo estás? Todo genial!
        ```a2ui
        {"createSurface":{"surfaceId":"s1"}}
        ```
        """
        let cleaned = MarkdownSpeechStripper.cleanForSpeech(raw)
        XCTAssertFalse(cleaned.contains("Razonamiento interno"))
        XCTAssertFalse(cleaned.contains("createSurface"))
        XCTAssertFalse(cleaned.contains("**"))
        XCTAssertFalse(cleaned.contains("##"))
        XCTAssertTrue(cleaned.contains("Hola mundo."))

        let split = MarkdownSpeechStripper.splitIntoSentences("Primera frase. Segunda frase? Tercera en curso")
        XCTAssertEqual(split.sentences, ["Primera frase.", "Segunda frase?"])
        XCTAssertEqual(split.remainder, " Tercera en curso")
    }

    // MARK: - 3. Conversation Branching

    @MainActor
    func testConversationBranchingCopiesMessagesUpToTarget() throws {
        let schema = Schema([
            Conversation.self,
            ChatMessage.self,
            ImageAttachment.self,
            DocumentAttachment.self,
            ProjectFolder.self,
            MemoryItem.self,
            TokenUsageRecord.self
        ])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(isStoredInMemoryOnly: true)])
        let context = container.mainContext

        let projectID = UUID()
        let conv = Conversation(
            title: "Plan Contabo",
            providerOverride: "nan_builders",
            modelOverride: "claude-sonnet-5-5",
            systemPromptOverride: "Prompt fijo",
            temperatureOverride: 0.4,
            a2uiEnabledOverride: true,
            webSearchEnabledOverride: true,
            projectID: projectID
        )
        context.insert(conv)

        let t0 = Date(timeIntervalSince1970: 1000)
        let m1 = ChatMessage(role: .user, content: "Paso 1", createdAt: t0, conversation: conv)
        let m2 = ChatMessage(role: .assistant, content: "Respuesta 1", createdAt: t0.addingTimeInterval(1), reasoningContent: "Pensado", promptTokens: 50, completionTokens: 80, conversation: conv)
        let m3 = ChatMessage(role: .user, content: "Paso 2 (no debe entrar)", createdAt: t0.addingTimeInterval(2), conversation: conv)
        for m in [m1, m2, m3] {
            context.insert(m)
            conv.messages.append(m)
        }
        try context.save()

        let branched = try XCTUnwrap(ConversationBrancher.branch(conversation: conv, upTo: m2, in: context))
        XCTAssertEqual(branched.title, "Plan Contabo (rama)")
        XCTAssertEqual(branched.projectID, projectID)
        XCTAssertEqual(branched.providerOverride, "nan_builders")
        XCTAssertEqual(branched.modelOverride, "claude-sonnet-5-5")
        XCTAssertEqual(branched.a2uiEnabledOverride, true)
        XCTAssertEqual(branched.webSearchEnabledOverride, true)
        XCTAssertEqual(branched.orderedMessages.count, 2)
        XCTAssertEqual(branched.orderedMessages.map(\.content), ["Paso 1", "Respuesta 1"])
        XCTAssertEqual(branched.orderedMessages[1].reasoningContent, "Pensado")
        XCTAssertEqual(branched.orderedMessages[1].totalTokens, 130)
    }

    // MARK: - 4. JSON Backup Round-Trip (Zero API Keys)

    @MainActor
    func testBackupRoundTripExcludesAPIKeysAndDeduplicatesOnImport() throws {
        let suiteName = "test.backup.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.appearanceMode = .oled
        settings.chatFontScale = .large
        settings.writingStyle.forbidEmDash = true
        settings.writingStyle.personality = .directTechnical
        settings.setAPIKey("sk-super-secret-do-not-export-999", for: .openAI)

        let schema = Schema([
            Conversation.self,
            ChatMessage.self,
            ImageAttachment.self,
            DocumentAttachment.self,
            ProjectFolder.self,
            MemoryItem.self,
            TokenUsageRecord.self
        ])
        let sourceContainer = try ModelContainer(for: schema, configurations: [ModelConfiguration(isStoredInMemoryOnly: true)])
        let srcCtx = sourceContainer.mainContext

        let proj = ProjectFolder(name: "Infra", icon: "server.rack", colorHex: "#007AFF", systemPrompt: "Linux")
        let conv = Conversation(title: "Nginx", projectID: proj.id)
        let msg = ChatMessage(role: .user, content: "Configura TLS", conversation: conv)
        let mem = MemoryItem(content: "Vive en Sevilla", category: "Perfil")
        srcCtx.insert(proj)
        srcCtx.insert(conv)
        srcCtx.insert(msg)
        conv.messages.append(msg)
        srcCtx.insert(mem)
        try srcCtx.save()

        let backup = BackupService.exportBackup(context: srcCtx, settings: settings)
        let data = try BackupService.encode(backup)
        let jsonString = String(data: data, encoding: .utf8) ?? ""

        // Verify ZERO API keys in JSON output
        XCTAssertFalse(jsonString.contains("sk-super-secret-do-not-export-999"))
        XCTAssertFalse(jsonString.lowercased().contains("apikey"))
        XCTAssertFalse(jsonString.lowercased().contains("api_key"))

        let decoded = try BackupService.decode(data)
        XCTAssertEqual(decoded.version, ChatIABackup.currentVersion)
        XCTAssertEqual(decoded.preferences.appearanceMode, .oled)
        XCTAssertEqual(decoded.preferences.chatFontScale, .large)
        XCTAssertTrue(decoded.preferences.writingStyle.forbidEmDash)

        // Import into fresh container + fresh settings
        let targetSuite = "test.backup.target.\(UUID().uuidString)"
        let targetDefaults = try XCTUnwrap(UserDefaults(suiteName: targetSuite))
        defer { targetDefaults.removePersistentDomain(forName: targetSuite) }
        let targetSettings = SettingsStore(defaults: targetDefaults)
        let targetContainer = try ModelContainer(for: schema, configurations: [ModelConfiguration(isStoredInMemoryOnly: true)])
        let dstCtx = targetContainer.mainContext

        let firstImport = try BackupService.importBackup(decoded, into: dstCtx, settings: targetSettings)
        XCTAssertEqual(firstImport.projectsAdded, 1)
        XCTAssertEqual(firstImport.conversationsAdded, 1)
        XCTAssertEqual(firstImport.messagesAdded, 1)
        XCTAssertEqual(firstImport.memoriesAdded, 1)
        XCTAssertEqual(targetSettings.appearanceMode, .oled)
        XCTAssertEqual(targetSettings.chatFontScale, .large)
        XCTAssertTrue(targetSettings.writingStyle.forbidEmDash)

        // Second import of same backup must deduplicate by UUID
        let secondImport = try BackupService.importBackup(decoded, into: dstCtx, settings: targetSettings)
        XCTAssertEqual(secondImport.projectsAdded, 0)
        XCTAssertEqual(secondImport.conversationsAdded, 0)
        XCTAssertEqual(secondImport.messagesAdded, 0)
        XCTAssertEqual(secondImport.memoriesAdded, 0)
    }

    // MARK: - 5. Editable Presets & Reset

    func testEditablePresetsAndResetToDefaults() throws {
        let suiteName = "test.presets.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        XCTAssertEqual(settings.promptPresets.count, BuiltInPromptPresets.all.count)

        // Edit a built-in preset
        var first = try XCTUnwrap(settings.promptPresets.first)
        first.name = "Asistente editado"
        first.prompt = "Prompt personalizado"
        settings.updatePromptPreset(first)
        XCTAssertEqual(settings.promptPresets.first?.name, "Asistente editado")

        // Add custom preset
        settings.addPromptPreset(name: "Mi preset", prompt: "Haz X", icon: "bolt", subtitle: "Rápido")
        XCTAssertEqual(settings.promptPresets.count, BuiltInPromptPresets.all.count + 1)

        // Reset restores built-ins while keeping custom presets
        settings.resetPromptPresetsToDefaults()
        XCTAssertEqual(settings.promptPresets.first?.name, BuiltInPromptPresets.all.first?.name)
        XCTAssertTrue(settings.promptPresets.contains(where: { $0.name == "Mi preset" }))
    }

    // MARK: - 6. WritingStyleConfig Prompt Generation

    func testWritingStylePromptBlockAndInjection() throws {
        var style = WritingStyleConfig()
        XCTAssertNil(style.promptBlock())

        style.personality = .directTechnical
        style.forbidEmDash = true
        style.noFiller = true
        style.conciseMode = true
        style.customWritingRules = "Usa ejemplos en Swift."

        let block = try XCTUnwrap(style.promptBlock())
        XCTAssertTrue(block.contains("NUNCA uses rayas largas (—)"))
        XCTAssertTrue(block.contains("Sin saludos"))
        XCTAssertTrue(block.contains("conciso"))
        XCTAssertTrue(block.contains("Usa ejemplos en Swift."))

        let suiteName = "test.style.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.writingStyle = style
        let conv = Conversation(a2uiEnabledOverride: false, webSearchEnabledOverride: false)
        let resolved = settings.resolvedSystemPrompt(for: conv)
        XCTAssertTrue(resolved.contains("NUNCA uses rayas largas (—)"))

        let adHoc = settings.buildAdHocSystemPrompt(webSearchEnabled: false, a2uiEnabled: false)
        XCTAssertTrue(adHoc.contains("NUNCA uses rayas largas (—)"))
    }

    // MARK: - 7. Rich Presets: Backward-Compatible Decoding & Activation

    func testPromptPresetBackwardCompatibleDecoding() throws {
        let legacyJSON = """
        {
            "id": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
            "name": "Legacy",
            "prompt": "Sé breve.",
            "isBuiltIn": false
        }
        """
        let decoded = try JSONDecoder().decode(PromptPreset.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decoded.name, "Legacy")
        XCTAssertEqual(decoded.prompt, "Sé breve.")
        XCTAssertEqual(decoded.category, .general)
        XCTAssertNil(decoded.starterPrompt)
        XCTAssertNil(decoded.temperature)
        XCTAssertNil(decoded.webSearchPreferred)
    }

    func testApplyPresetGovernsPromptTemperatureAndWebSearch() throws {
        let suiteName = "test.preset.apply.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.defaultTemperature = 0.7
        settings.webSearchEnabledByDefault = false
        settings.writingStyle.forbidEmDash = true
        settings.writingStyle.addWritingRule("Cita siempre la versión exacta.")

        let conv = Conversation(a2uiEnabledOverride: false)
        let researcher = try XCTUnwrap(settings.promptPresets.first(where: { $0.name == "Investigador con fuentes" }))

        settings.applyPreset(researcher, to: conv)
        XCTAssertEqual(settings.activePreset(for: conv)?.id, researcher.id)
        XCTAssertEqual(settings.resolvedTemperature(for: conv), 0.3)
        XCTAssertTrue(settings.resolvedWebSearchEnabled(for: conv))

        let resolved = settings.resolvedSystemPrompt(for: conv)
        XCTAssertTrue(resolved.contains("investigador riguroso"))
        XCTAssertTrue(resolved.contains("NUNCA uses rayas largas (—)"))
        XCTAssertTrue(resolved.contains("Cita siempre la versión exacta."))

        // Switching to Code preset updates temperature to 0.2
        let coder = try XCTUnwrap(settings.promptPresets.first(where: { $0.name == "Ingeniero iOS / Código" }))
        settings.applyPreset(coder, to: conv)
        XCTAssertEqual(settings.activePreset(for: conv)?.id, coder.id)
        XCTAssertEqual(settings.resolvedTemperature(for: conv), 0.2)

        // Clearing preset restores global defaults
        settings.applyPreset(nil, to: conv)
        XCTAssertNil(settings.activePreset(for: conv))
        XCTAssertEqual(settings.resolvedTemperature(for: conv), 0.7)
        XCTAssertFalse(settings.resolvedWebSearchEnabled(for: conv))
    }

    // MARK: - 8. WritingStyleConfig Quick Rules, Traits, Legacy Migration & Backward-Compatible Decoding

    func testWritingStyleQuickRulesTraitsAndLegacyMigration() throws {
        let legacyJSON = """
        {
            "personality": "directTechnical",
            "customPersonality": "Ingeniero pragmático",
            "forbidEmDash": true,
            "noFiller": false,
            "conciseMode": true,
            "spainSpanish": true,
            "avoidUnnecessaryLists": false,
            "customWritingRules": "- Usa ejemplos reales\\n• Sin rodeos"
        }
        """
        var style = try JSONDecoder().decode(WritingStyleConfig.self, from: Data(legacyJSON.utf8))
        XCTAssertTrue(style.forbidEmDash)
        XCTAssertFalse(style.noEmojis)
        XCTAssertTrue(style.customRuleItems.isEmpty)

        style.migrateLegacyTextIfNeeded()
        XCTAssertEqual(style.customWritingRules, "")
        XCTAssertEqual(style.customRuleItems, ["Usa ejemplos reales", "Sin rodeos"])
        XCTAssertEqual(style.customPersonality, "")
        XCTAssertEqual(style.customPersonalityTraits, ["Ingeniero pragmático"])

        // Adding duplicates is ignored case-insensitively
        style.addWritingRule("  usa ejemplos reales ")
        XCTAssertEqual(style.customRuleItems.count, 2)

        // Adding & removing new rules and traits
        style.addWritingRule("Incluye complejidad Big-O")
        XCTAssertEqual(style.customRuleItems.count, 3)
        style.removeWritingRule("Sin rodeos")
        XCTAssertEqual(style.customRuleItems, ["Usa ejemplos reales", "Incluye complejidad Big-O"])

        style.directLead = true
        style.informalTu = true
        style.noEmojis = true
        style.challengeAssumptions = true
        style.cleanCodeNoObviousComments = true
        style.useClearLists = true
        style.addPersonalityTrait("Escéptico con el hype")

        let block = try XCTUnwrap(style.promptBlock())
        XCTAssertTrue(block.contains("NUNCA uses rayas largas (—)"))
        XCTAssertTrue(block.contains("Ve al grano desde la primera frase"))
        XCTAssertTrue(block.contains("tuteo cercano"))
        XCTAssertTrue(block.contains("No uses emojis"))
        XCTAssertTrue(block.contains("Cuestiona supuestos débiles"))
        XCTAssertTrue(block.contains("evita comentarios obvios"))
        XCTAssertTrue(block.contains("listas claras"))
        XCTAssertTrue(block.contains("Escéptico con el hype"))
        XCTAssertTrue(block.contains("Incluye complejidad Big-O"))
        XCTAssertGreaterThanOrEqual(style.activeRuleCount, 12)
    }

    func testBrandThemeUsesOfficialHelmcodePalette() {
        XCTAssertEqual(BrandTheme.indigoHex, 0x4934E1)
        XCTAssertEqual(BrandTheme.indigoDarkTextHex, 0x818CF8)
        XCTAssertEqual(BrandTheme.darkBackgroundHex, 0x0A0A0A)
        XCTAssertEqual(BrandTheme.darkSurfaceHex, 0x111111)
        XCTAssertEqual(BrandTheme.darkSurfaceRaisedHex, 0x161616)
        XCTAssertEqual(AppBranding.studioName, "Helmcode")
        XCTAssertTrue(AppBranding.versionFooter.contains("Helmcode"))
    }
}
