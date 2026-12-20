import Foundation
import Observation

@Observable
final class SettingsStore {
    private enum Keys {
        static let selectedProvider = "settings.selectedProvider"
        static let customBaseURL = "settings.customBaseURL"
        static let customProviders = "settings.customProviders"
        static let customPromptPresets = "settings.customPromptPresets"
        static let promptPresets = "settings.promptPresets"
        static let appearanceMode = "settings.appearanceMode"
        static let chatFontScale = "settings.chatFontScale"
        static let writingStyle = "settings.writingStyle"
        static let voiceSilenceDelay = "settings.voiceSilenceDelay"
        static let voiceSpeechRate = "settings.voiceSpeechRate"
        static let voiceAutoListen = "settings.voiceAutoListen"
        static let notifyOnCompletion = "settings.notifyOnCompletion"
        static let notifyOnlyInBackground = "settings.notifyOnlyInBackground"
        static let notifySoundEnabled = "settings.notifySoundEnabled"
        static let defaultSystemPrompt = "settings.defaultSystemPrompt"
        static let defaultTemperature = "settings.defaultTemperature"
        static let defaultA2UIEnabled = "settings.defaultA2UIEnabled"
        static let webSearchEnabledByDefault = "settings.webSearchEnabledByDefault"
        static let webSearchEngine = "settings.webSearchEngine"
        static let webSearchMaxResults = "settings.webSearchMaxResults"
        static let memoryEnabled = "settings.memoryEnabled"
        static let faceIDLockEnabled = "settings.faceIDLockEnabled"
        static let appSwitcherPrivacyEnabled = "settings.appSwitcherPrivacyEnabled"
        static let hiddenModelsByProvider = "settings.hiddenModelsByProvider"
        static let tavilyKeychainAccount = "websearch.tavily.apiKey"
        static let braveKeychainAccount = "websearch.brave.apiKey"
        static let migratedLegacyCustom = "settings.migratedLegacyCustom"
        static func defaultModel(_ provider: ProviderID) -> String {
            "settings.defaultModel.\(provider.rawValue)"
        }
        static func cachedModels(_ provider: ProviderID) -> String {
            "settings.cachedModels.\(provider.rawValue)"
        }
        static func extraModels(_ provider: ProviderID) -> String {
            "settings.extraModels.\(provider.rawValue)"
        }
    }

    static let defaultSystemPromptText = "Eres un asistente útil, claro y conciso. Responde en el idioma del usuario."

    var selectedProviderID: ProviderID {
        didSet { defaults.set(selectedProviderID.rawValue, forKey: Keys.selectedProvider) }
    }

    var defaultSystemPrompt: String {
        didSet { defaults.set(defaultSystemPrompt, forKey: Keys.defaultSystemPrompt) }
    }

    var defaultTemperature: Double {
        didSet { defaults.set(defaultTemperature, forKey: Keys.defaultTemperature) }
    }

    var defaultA2UIEnabled: Bool {
        didSet { defaults.set(defaultA2UIEnabled, forKey: Keys.defaultA2UIEnabled) }
    }

    var webSearchEnabledByDefault: Bool {
        didSet { defaults.set(webSearchEnabledByDefault, forKey: Keys.webSearchEnabledByDefault) }
    }

    var webSearchEngine: WebSearchEngine {
        didSet { defaults.set(webSearchEngine.rawValue, forKey: Keys.webSearchEngine) }
    }

    var webSearchMaxResults: Int {
        didSet {
            let clamped = min(max(webSearchMaxResults, 3), 20)
            if clamped != webSearchMaxResults { webSearchMaxResults = clamped; return }
            defaults.set(webSearchMaxResults, forKey: Keys.webSearchMaxResults)
        }
    }

    var tavilyAPIKey: String {
        didSet { KeychainService.saveSecret(tavilyAPIKey, account: Keys.tavilyKeychainAccount) }
    }

    var braveAPIKey: String {
        didSet { KeychainService.saveSecret(braveAPIKey, account: Keys.braveKeychainAccount) }
    }

    var memoryEnabled: Bool {
        didSet { defaults.set(memoryEnabled, forKey: Keys.memoryEnabled) }
    }

    var faceIDLockEnabled: Bool {
        didSet { defaults.set(faceIDLockEnabled, forKey: Keys.faceIDLockEnabled) }
    }

    var appSwitcherPrivacyEnabled: Bool {
        didSet { defaults.set(appSwitcherPrivacyEnabled, forKey: Keys.appSwitcherPrivacyEnabled) }
    }

    var hiddenModelsByProvider: [String: Set<String>] {
        didSet { persistHiddenModels() }
    }

    var customProviders: [StoredCustomProvider] {
        didSet { persistCustomProviders() }
    }

    var promptPresets: [PromptPreset] {
        didSet { persistAllPromptPresets() }
    }

    var customPromptPresets: [PromptPreset] {
        get { promptPresets.filter { !$0.isBuiltIn } }
        set {
            let builtIns = promptPresets.filter(\.isBuiltIn)
            promptPresets = builtIns + newValue
        }
    }

    var appearanceMode: AppAppearanceMode {
        didSet {
            AppTheme.isOLEDMode = appearanceMode.isOLED
            defaults.set(appearanceMode.rawValue, forKey: Keys.appearanceMode)
        }
    }

    var chatFontScale: ChatFontScale {
        didSet { defaults.set(chatFontScale.rawValue, forKey: Keys.chatFontScale) }
    }

    var writingStyle: WritingStyleConfig {
        didSet { persistWritingStyle() }
    }

    var voiceSilenceDelay: Double {
        didSet {
            let clamped = min(max(voiceSilenceDelay, 1.0), 3.0)
            if abs(clamped - voiceSilenceDelay) > 0.001 { voiceSilenceDelay = clamped; return }
            defaults.set(voiceSilenceDelay, forKey: Keys.voiceSilenceDelay)
        }
    }

    var voiceSpeechRate: Double {
        didSet {
            let clamped = min(max(voiceSpeechRate, 0.40), 0.60)
            if abs(clamped - voiceSpeechRate) > 0.001 { voiceSpeechRate = clamped; return }
            defaults.set(voiceSpeechRate, forKey: Keys.voiceSpeechRate)
        }
    }

    var voiceAutoListen: Bool {
        didSet { defaults.set(voiceAutoListen, forKey: Keys.voiceAutoListen) }
    }

    var notifyOnCompletion: Bool {
        didSet { defaults.set(notifyOnCompletion, forKey: Keys.notifyOnCompletion) }
    }

    var notifyOnlyInBackground: Bool {
        didSet { defaults.set(notifyOnlyInBackground, forKey: Keys.notifyOnlyInBackground) }
    }

    var notifySoundEnabled: Bool {
        didSet { defaults.set(notifySoundEnabled, forKey: Keys.notifySoundEnabled) }
    }

    /// Copias en memoria de las claves; el valor real vive solo en el Llavero.
    private var apiKeys: [String: String]
    private var defaultModels: [String: String]
    private var cachedModelsByProvider: [String: [String]]
    private var extraModelsByProvider: [String: [String]]
    private let defaults: UserDefaults

    var isFetchingModels = false
    var modelsFetchError: String?
    var fetchingProviderID: ProviderID?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        KeychainService.migrateLegacyKeyIfNeeded()
        KeychainService.migrateAccessibilityIfNeeded(defaults: defaults)

        let storedCustom = Self.loadCustomProviders(from: defaults)
        customProviders = storedCustom
        promptPresets = Self.loadAllPromptPresets(from: defaults)
        let resolvedAppearance: AppAppearanceMode
        if let rawAppearance = defaults.string(forKey: Keys.appearanceMode),
           let parsedAppearance = AppAppearanceMode(rawValue: rawAppearance) {
            resolvedAppearance = parsedAppearance
        } else {
            resolvedAppearance = .system
        }
        appearanceMode = resolvedAppearance
        AppTheme.isOLEDMode = resolvedAppearance.isOLED

        if let rawScale = defaults.string(forKey: Keys.chatFontScale),
           let parsedScale = ChatFontScale(rawValue: rawScale) {
            chatFontScale = parsedScale
        } else {
            chatFontScale = .medium
        }
        writingStyle = Self.loadWritingStyle(from: defaults)

        if defaults.object(forKey: Keys.voiceSilenceDelay) != nil {
            voiceSilenceDelay = min(max(defaults.double(forKey: Keys.voiceSilenceDelay), 1.0), 3.0)
        } else {
            voiceSilenceDelay = 1.6
        }
        if defaults.object(forKey: Keys.voiceSpeechRate) != nil {
            voiceSpeechRate = min(max(defaults.double(forKey: Keys.voiceSpeechRate), 0.40), 0.60)
        } else {
            voiceSpeechRate = 0.50
        }
        if defaults.object(forKey: Keys.voiceAutoListen) != nil {
            voiceAutoListen = defaults.bool(forKey: Keys.voiceAutoListen)
        } else {
            voiceAutoListen = true
        }

        notifyOnCompletion = defaults.bool(forKey: Keys.notifyOnCompletion)
        if defaults.object(forKey: Keys.notifyOnlyInBackground) != nil {
            notifyOnlyInBackground = defaults.bool(forKey: Keys.notifyOnlyInBackground)
        } else {
            notifyOnlyInBackground = true
        }
        if defaults.object(forKey: Keys.notifySoundEnabled) != nil {
            notifySoundEnabled = defaults.bool(forKey: Keys.notifySoundEnabled)
        } else {
            notifySoundEnabled = true
        }

        if let raw = defaults.string(forKey: Keys.selectedProvider), !raw.isEmpty {
            selectedProviderID = ProviderID(rawValue: raw)
        } else {
            selectedProviderID = .nanBuilders
        }

        defaultSystemPrompt = defaults.string(forKey: Keys.defaultSystemPrompt) ?? Self.defaultSystemPromptText
        if defaults.object(forKey: Keys.defaultTemperature) != nil {
            defaultTemperature = defaults.double(forKey: Keys.defaultTemperature)
        } else {
            defaultTemperature = 0.7
        }
        defaultA2UIEnabled = defaults.bool(forKey: Keys.defaultA2UIEnabled)
        if defaults.object(forKey: Keys.memoryEnabled) != nil {
            memoryEnabled = defaults.bool(forKey: Keys.memoryEnabled)
        } else {
            memoryEnabled = true
        }
        faceIDLockEnabled = defaults.bool(forKey: Keys.faceIDLockEnabled)
        if defaults.object(forKey: Keys.appSwitcherPrivacyEnabled) != nil {
            appSwitcherPrivacyEnabled = defaults.bool(forKey: Keys.appSwitcherPrivacyEnabled)
        } else {
            appSwitcherPrivacyEnabled = true
        }
        hiddenModelsByProvider = Self.loadHiddenModels(from: defaults)
        if defaults.object(forKey: Keys.webSearchEnabledByDefault) != nil {
            webSearchEnabledByDefault = defaults.bool(forKey: Keys.webSearchEnabledByDefault)
        } else {
            webSearchEnabledByDefault = true
        }
        if let rawEngine = defaults.string(forKey: Keys.webSearchEngine),
           let parsedEngine = WebSearchEngine(rawValue: rawEngine) {
            webSearchEngine = parsedEngine
        } else {
            webSearchEngine = .duckDuckGo
        }
        if defaults.object(forKey: Keys.webSearchMaxResults) != nil {
            webSearchMaxResults = min(max(defaults.integer(forKey: Keys.webSearchMaxResults), 3), 20)
        } else {
            webSearchMaxResults = 15
        }
        tavilyAPIKey = KeychainService.readSecret(account: Keys.tavilyKeychainAccount)
        braveAPIKey = KeychainService.readSecret(account: Keys.braveKeychainAccount)

        var keys: [String: String] = [:]
        var models: [String: String] = [:]
        var cached: [String: [String]] = [:]
        var extra: [String: [String]] = [:]
        for profile in ProviderCatalog.builtIn + storedCustom.map({ $0.asProfile() }) {
            let storedKey = KeychainService.readAPIKey(for: profile.id)
            keys[profile.id.rawValue] = storedKey
            let storedModel = defaults.string(forKey: Keys.defaultModel(profile.id)) ?? ""
            models[profile.id.rawValue] = storedModel.isEmpty ? profile.defaultModel : storedModel
            cached[profile.id.rawValue] = defaults.stringArray(forKey: Keys.cachedModels(profile.id)) ?? []
            extra[profile.id.rawValue] = defaults.stringArray(forKey: Keys.extraModels(profile.id)) ?? []
        }
        apiKeys = keys
        defaultModels = models
        cachedModelsByProvider = cached
        extraModelsByProvider = extra

        migrateLegacyCustomProviderIfNeeded()
#if DEBUG
        if defaults === UserDefaults.standard {
            seedLocalDebugProvidersIfNeeded()
        }
#endif
        if profile(for: selectedProviderID).id != selectedProviderID && !selectedProviderID.isBuiltIn {
            if customProviders.contains(where: { $0.id == selectedProviderID.rawValue }) == false {
                selectedProviderID = .nanBuilders
            }
        }
    }

    var allProfiles: [ProviderProfile] {
        ProviderCatalog.builtIn + customProviders.map { $0.asProfile() }
    }

    var allPromptPresets: [PromptPreset] {
        promptPresets
    }

    var selectedProfile: ProviderProfile {
        profile(for: selectedProviderID)
    }

    func profile(for id: ProviderID) -> ProviderProfile {
        ProviderCatalog.profile(for: id, customProviders: customProviders.map { $0.asProfile() })
    }

    func apiKey(for provider: ProviderID) -> String {
        apiKeys[provider.rawValue] ?? KeychainService.readAPIKey(for: provider)
    }

    func setAPIKey(_ value: String, for provider: ProviderID) {
        apiKeys[provider.rawValue] = value
        KeychainService.saveAPIKey(value, for: provider)
    }

    func defaultModel(for provider: ProviderID) -> String {
        defaultModels[provider.rawValue] ?? profile(for: provider).defaultModel
    }

    func setDefaultModel(_ value: String, for provider: ProviderID) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = trimmed.isEmpty ? profile(for: provider).defaultModel : trimmed
        defaultModels[provider.rawValue] = resolved
        defaults.set(resolved, forKey: Keys.defaultModel(provider))
    }

    func cachedModels(for provider: ProviderID) -> [String] {
        cachedModelsByProvider[provider.rawValue] ?? []
    }

    func extraModels(for provider: ProviderID) -> [String] {
        extraModelsByProvider[provider.rawValue] ?? []
    }

    func addExtraModel(_ raw: String, for provider: ProviderID) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var models = extraModels(for: provider)
        if !models.contains(trimmed) && !profile(for: provider).presetModels.contains(trimmed) {
            models.append(trimmed)
            extraModelsByProvider[provider.rawValue] = models
            defaults.set(models, forKey: Keys.extraModels(provider))
        }
        setDefaultModel(trimmed, for: provider)
    }

    func removeExtraModel(_ model: String, for provider: ProviderID) {
        var models = extraModels(for: provider)
        models.removeAll { $0 == model }
        extraModelsByProvider[provider.rawValue] = models
        defaults.set(models, forKey: Keys.extraModels(provider))
        if defaultModel(for: provider) == model {
            setDefaultModel(profile(for: provider).defaultModel, for: provider)
        }
    }

    func availableModels(for provider: ProviderID) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for id in profile(for: provider).presetModels + extraModels(for: provider) + cachedModels(for: provider) {
            if seen.insert(id).inserted {
                result.append(id)
            }
        }
        return result
    }

    func isModelHidden(_ modelId: String, for providerKey: String) -> Bool {
        hiddenModelsByProvider[providerKey]?.contains(modelId) ?? false
    }

    func isModelHidden(_ modelId: String, for provider: ProviderID) -> Bool {
        isModelHidden(modelId, for: provider.rawValue)
    }

    func setModelHidden(_ modelId: String, hidden: Bool, for providerKey: String) {
        let trimmed = modelId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var set = hiddenModelsByProvider[providerKey] ?? []
        if hidden {
            set.insert(trimmed)
        } else {
            set.remove(trimmed)
        }
        if set.isEmpty {
            hiddenModelsByProvider.removeValue(forKey: providerKey)
        } else {
            hiddenModelsByProvider[providerKey] = set
        }
    }

    func setModelHidden(_ modelId: String, hidden: Bool, for provider: ProviderID) {
        setModelHidden(modelId, hidden: hidden, for: provider.rawValue)
    }

    func hideAllModels(_ models: [String], except kept: String?, for providerKey: String) {
        var set = hiddenModelsByProvider[providerKey] ?? []
        let keptTrimmed = kept?.trimmingCharacters(in: .whitespacesAndNewlines)
        for model in models {
            let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if let keptTrimmed, !keptTrimmed.isEmpty, trimmed == keptTrimmed {
                set.remove(trimmed)
            } else {
                set.insert(trimmed)
            }
        }
        if set.isEmpty {
            hiddenModelsByProvider.removeValue(forKey: providerKey)
        } else {
            hiddenModelsByProvider[providerKey] = set
        }
    }

    func hideAllModels(_ models: [String], except kept: String?, for provider: ProviderID) {
        hideAllModels(models, except: kept, for: provider.rawValue)
    }

    func showAllModels(for providerKey: String) {
        hiddenModelsByProvider.removeValue(forKey: providerKey)
    }

    func showAllModels(for provider: ProviderID) {
        showAllModels(for: provider.rawValue)
    }

    func visibleModels(from allModels: [String], for providerKey: String, alwaysInclude currentModel: String?) -> [String] {
        let hidden = hiddenModelsByProvider[providerKey] ?? []
        let trimmedCurrent = currentModel?.trimmingCharacters(in: .whitespacesAndNewlines)
        var seen = Set<String>()
        var result: [String] = []
        for id in allModels {
            let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let isCurrent = trimmedCurrent != nil && !trimmedCurrent!.isEmpty && trimmed == trimmedCurrent
            if (!hidden.contains(trimmed) || isCurrent), seen.insert(trimmed).inserted {
                result.append(trimmed)
            }
        }
        if let trimmedCurrent, !trimmedCurrent.isEmpty, seen.insert(trimmedCurrent).inserted {
            result.append(trimmedCurrent)
        }
        return result
    }

    func visibleModels(for provider: ProviderID, alwaysInclude currentModel: String? = nil) -> [String] {
        let active = currentModel ?? defaultModel(for: provider)
        return visibleModels(from: availableModels(for: provider), for: provider.rawValue, alwaysInclude: active)
    }

    func hiddenModelCount(for provider: ProviderID) -> Int {
        let all = Set(availableModels(for: provider))
        let hidden = hiddenModelsByProvider[provider.rawValue] ?? []
        return all.intersection(hidden).count
    }


    func baseURL(for provider: ProviderID) -> String {
        BaseURLNormalizer.normalize(profile(for: provider).defaultBaseURL)
    }

    func resolvedProvider(for conversation: Conversation) -> ProviderProfile {
        profile(forRawConversation: conversation.providerOverride)
    }

    func resolvedModel(for conversation: Conversation) -> String {
        let override = conversation.modelOverride?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !override.isEmpty { return override }
        return defaultModel(for: resolvedProvider(for: conversation).id)
    }

    func resolvedA2UIEnabled(for conversation: Conversation) -> Bool {
        conversation.a2uiEnabledOverride ?? defaultA2UIEnabled
    }

    func resolvedWebSearchEnabled(for conversation: Conversation) -> Bool {
        conversation.webSearchEnabledOverride ?? webSearchEnabledByDefault
    }

    func webSearchConfig(for conversation: Conversation) -> WebSearchConfig {
        WebSearchConfig(
            enabled: resolvedWebSearchEnabled(for: conversation),
            engine: webSearchEngine,
            tavilyAPIKey: tavilyAPIKey,
            braveAPIKey: braveAPIKey,
            maxResults: webSearchMaxResults
        )
    }

    func resolvedSystemPrompt(
        for conversation: Conversation,
        project: ProjectFolder? = nil,
        memories: [MemoryItem] = [],
        includeMemory: Bool = true
    ) -> String {
        let activePresetPrompt = activePreset(for: conversation)?.prompt
        let base = (conversation.systemPromptOverride ?? activePresetPrompt ?? defaultSystemPrompt)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var sections: [String] = []
        if !base.isEmpty {
            sections.append(base)
        }
        if let project {
            let projPrompt = project.systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
            if !projPrompt.isEmpty {
                sections.append("[Instrucciones del proyecto \"\(project.name)\"]\n\(projPrompt)")
            }
            let docs = project.referenceDocs
            if !docs.isEmpty {
                let blocks = docs.map(\.promptBlock).joined(separator: "\n\n")
                sections.append("[Documentos de referencia del proyecto \"\(project.name)\"]\n\(blocks)")
            }
        }
        if includeMemory && memoryEnabled {
            let active = memories.filter { $0.isEnabled && !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            if !active.isEmpty {
                let bullets = active.map { "- [\($0.category)] \($0.content.trimmingCharacters(in: .whitespacesAndNewlines))" }.joined(separator: "\n")
                sections.append("[Memoria local del usuario]\nTen en cuenta estos hechos y preferencias del usuario cuando sean relevantes:\n\(bullets)")
            }
        }
        if let styleBlock = writingStyle.promptBlock() {
            sections.append(styleBlock)
        }
        if resolvedWebSearchEnabled(for: conversation) {
            sections.append(WebSearchPromptBuilder.instructions())
        }
        if resolvedA2UIEnabled(for: conversation) {
            sections.append(A2UIPromptBuilder.instructions)
        }
        return sections.joined(separator: "\n\n")
    }

    func buildAdHocSystemPrompt(
        basePrompt: String? = nil,
        webSearchEnabled: Bool,
        a2uiEnabled: Bool,
        memories: [MemoryItem] = [],
        includeMemory: Bool = false
    ) -> String {
        let base = (basePrompt ?? defaultSystemPrompt).trimmingCharacters(in: .whitespacesAndNewlines)
        var sections: [String] = []
        if !base.isEmpty {
            sections.append(base)
        }
        if includeMemory && memoryEnabled {
            let active = memories.filter { $0.isEnabled && !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            if !active.isEmpty {
                let bullets = active.map { "- [\($0.category)] \($0.content.trimmingCharacters(in: .whitespacesAndNewlines))" }.joined(separator: "\n")
                sections.append("[Memoria local del usuario]\nTen en cuenta estos hechos y preferencias del usuario cuando sean relevantes:\n\(bullets)")
            }
        }
        if let styleBlock = writingStyle.promptBlock() {
            sections.append(styleBlock)
        }
        if webSearchEnabled {
            sections.append(WebSearchPromptBuilder.instructions())
        }
        if a2uiEnabled {
            sections.append(A2UIPromptBuilder.instructions)
        }
        return sections.joined(separator: "\n\n")
    }

    func resolvedTemperature(for conversation: Conversation) -> Double {
        conversation.temperatureOverride ?? activePreset(for: conversation)?.temperature ?? defaultTemperature
    }

    func activePreset(for conversation: Conversation) -> PromptPreset? {
        guard let id = conversation.activePresetID else { return nil }
        return promptPresets.first(where: { $0.id == id })
    }

    func applyPreset(_ preset: PromptPreset?, to conversation: Conversation) {
        if let preset {
            conversation.activePresetID = preset.id
            conversation.systemPromptOverride = preset.prompt
            conversation.temperatureOverride = preset.temperature
            if let webPref = preset.webSearchPreferred {
                conversation.webSearchEnabledOverride = webPref
            }
        } else {
            conversation.activePresetID = nil
            conversation.systemPromptOverride = nil
            conversation.temperatureOverride = nil
            conversation.webSearchEnabledOverride = nil
        }
        conversation.touch()
    }

    func resolvedBaseURL(for conversation: Conversation) -> String {
        baseURL(for: resolvedProvider(for: conversation).id)
    }

    func resolvedAPIKey(for conversation: Conversation) -> String {
        apiKey(for: resolvedProvider(for: conversation).id)
    }

    func requiresAPIKey(for conversation: Conversation) -> Bool {
        requiresAPIKey(for: resolvedProvider(for: conversation))
    }

    func requiresAPIKey(for profile: ProviderProfile) -> Bool {
        if profile.apiKeyOptional {
            return false
        }
        if !profile.isBuiltIn {
            let host = URL(string: profile.defaultBaseURL)?.host?.lowercased() ?? ""
            if host == "localhost" || host == "127.0.0.1" || host.hasSuffix(".local") {
                return false
            }
            if host.hasPrefix("192.168.") || host.hasPrefix("10.") {
                return false
            }
        }
        return profile.requiresAPIKey
    }

    func applyDefaults(to conversation: Conversation) {
        conversation.providerOverride = selectedProviderID.rawValue
        conversation.modelOverride = defaultModel(for: selectedProviderID)
    }

    func upsertCustomProvider(_ stored: StoredCustomProvider, apiKey: String) {
        var next = stored
        next.baseURL = BaseURLNormalizer.normalize(stored.baseURL)
        next.models = uniqueModels(stored.models)
        if next.defaultModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            next.defaultModel = next.models.first ?? "modelo"
        }
        if let index = customProviders.firstIndex(where: { $0.id == next.id }) {
            customProviders[index] = next
        } else {
            customProviders.append(next)
        }
        setAPIKey(apiKey, for: ProviderID(rawValue: next.id))
        setDefaultModel(next.defaultModel, for: ProviderID(rawValue: next.id))
        extraModelsByProvider[next.id] = next.models
        defaults.set(next.models, forKey: Keys.extraModels(ProviderID(rawValue: next.id)))
    }

    func deleteCustomProvider(_ id: ProviderID) {
        customProviders.removeAll { $0.id == id.rawValue }
        setAPIKey("", for: id)
        if selectedProviderID == id {
            selectedProviderID = .nanBuilders
        }
    }

    func addPromptPreset(
        name: String,
        prompt: String,
        icon: String? = nil,
        subtitle: String? = nil,
        category: PresetCategory = .general,
        starterPrompt: String? = nil,
        temperature: Double? = nil,
        webSearchPreferred: Bool? = nil
    ) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedPrompt.isEmpty else { return }
        let trimmedIcon = icon?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSub = subtitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedStarter = starterPrompt?.trimmingCharacters(in: .whitespacesAndNewlines)
        promptPresets.append(
            PromptPreset(
                name: trimmedName,
                prompt: trimmedPrompt,
                isBuiltIn: false,
                icon: trimmedIcon?.isEmpty == false ? trimmedIcon : nil,
                subtitle: trimmedSub?.isEmpty == false ? trimmedSub : nil,
                category: category,
                starterPrompt: trimmedStarter?.isEmpty == false ? starterPrompt : nil,
                temperature: temperature,
                webSearchPreferred: webSearchPreferred
            )
        )
    }

    func updatePromptPreset(_ preset: PromptPreset) {
        if let index = promptPresets.firstIndex(where: { $0.id == preset.id }) {
            promptPresets[index] = preset
        }
    }

    func movePromptPresets(fromOffsets source: IndexSet, toOffset destination: Int) {
        promptPresets.move(fromOffsets: source, toOffset: destination)
    }

    func duplicatePromptPreset(_ preset: PromptPreset) {
        let copy = PromptPreset(
            id: UUID(),
            name: "\(preset.name) (copia)",
            prompt: preset.prompt,
            isBuiltIn: false,
            icon: preset.icon,
            subtitle: preset.subtitle,
            category: preset.category,
            starterPrompt: preset.starterPrompt,
            temperature: preset.temperature,
            webSearchPreferred: preset.webSearchPreferred
        )
        if let index = promptPresets.firstIndex(where: { $0.id == preset.id }) {
            promptPresets.insert(copy, at: index + 1)
        } else {
            promptPresets.append(copy)
        }
    }

    func deletePromptPreset(_ id: UUID) {
        promptPresets.removeAll { $0.id == id }
    }

    func resetPromptPresetsToDefaults() {
        let customOnes = promptPresets.filter { !$0.isBuiltIn }
        promptPresets = BuiltInPromptPresets.all + customOnes
    }

    func addCustomPromptPreset(name: String, prompt: String) {
        addPromptPreset(name: name, prompt: prompt)
    }

    func updateCustomPromptPreset(_ preset: PromptPreset) {
        updatePromptPreset(preset)
    }

    func deleteCustomPromptPreset(_ id: UUID) {
        deletePromptPreset(id)
    }

    @MainActor
    func fetchModels(for provider: ProviderID, using client: ChatAPIClient = ChatAPIClient()) async {
        isFetchingModels = true
        fetchingProviderID = provider
        modelsFetchError = nil
        defer {
            isFetchingModels = false
            fetchingProviderID = nil
        }

        let current = profile(for: provider)
        if requiresAPIKey(for: current) && apiKey(for: provider).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            modelsFetchError = APIClientError.missingAPIKey.errorDescription
            return
        }

        do {
            let ids = try await client.listModels(
                profile: current,
                baseURL: baseURL(for: provider),
                apiKey: apiKey(for: provider)
            )
            let sorted = ids.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            cachedModelsByProvider[provider.rawValue] = sorted
            defaults.set(sorted, forKey: Keys.cachedModels(provider))
        } catch {
            modelsFetchError = UserFacingError.message(for: error)
        }
    }

    private func profile(forRawConversation raw: String?) -> ProviderProfile {
        let resolved = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if resolved.isEmpty {
            return selectedProfile
        }
        if resolved == ProviderID.legacyCustom.rawValue, let first = customProviders.first {
            return first.asProfile()
        }
        return profile(for: ProviderID(rawValue: resolved))
    }

    private func persistCustomProviders() {
        if let data = try? JSONEncoder().encode(customProviders) {
            defaults.set(data, forKey: Keys.customProviders)
        }
    }

    private func persistAllPromptPresets() {
        if let data = try? JSONEncoder().encode(promptPresets) {
            defaults.set(data, forKey: Keys.promptPresets)
        }
    }


    private func persistHiddenModels() {
        let raw = hiddenModelsByProvider.mapValues { Array($0).sorted() }
        if let data = try? JSONEncoder().encode(raw) {
            defaults.set(data, forKey: Keys.hiddenModelsByProvider)
        }
    }

    private static func loadHiddenModels(from defaults: UserDefaults) -> [String: Set<String>] {
        guard let data = defaults.data(forKey: Keys.hiddenModelsByProvider),
              let decoded = try? JSONDecoder().decode([String: [String]].self, from: data) else {
            return [:]
        }
        return decoded.mapValues { Set($0) }
    }


#if DEBUG
    private func seedLocalDebugProvidersIfNeeded() {
        let env = ProcessInfo.processInfo.environment
        if apiKey(for: .nanBuilders).isEmpty,
           let envKey = env["NAN_BUILDERS_API_KEY"]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !envKey.isEmpty {
            setAPIKey(envKey, for: .nanBuilders)
        }
    }
#endif

    private func persistWritingStyle() {
        if let data = try? JSONEncoder().encode(writingStyle) {
            defaults.set(data, forKey: Keys.writingStyle)
        }
    }

    private func migrateLegacyCustomProviderIfNeeded() {
        if defaults.bool(forKey: Keys.migratedLegacyCustom) {
            return
        }
        let selectedRaw = defaults.string(forKey: Keys.selectedProvider) ?? ""
        let storedURL = defaults.string(forKey: Keys.customBaseURL) ?? ""
        let legacyKey = KeychainService.readAPIKey(for: .legacyCustom)
        let shouldMigrate = selectedRaw == ProviderID.legacyCustom.rawValue
            || !legacyKey.isEmpty
            || !storedURL.isEmpty

        if shouldMigrate && customProviders.isEmpty {
            let url = storedURL.isEmpty ? "https://api.openai.com/v1" : storedURL
            let stored = StoredCustomProvider(
                id: UUID().uuidString,
                name: "Personalizado",
                format: .openAICompatible,
                baseURL: url,
                defaultModel: defaults.string(forKey: Keys.defaultModel(.legacyCustom)) ?? "gpt-4o-mini",
                models: defaults.stringArray(forKey: Keys.cachedModels(.legacyCustom)) ?? [],
                apiKeyOptional: true
            )
            customProviders.append(stored)
            if !legacyKey.isEmpty {
                setAPIKey(legacyKey, for: ProviderID(rawValue: stored.id))
            }
            setDefaultModel(stored.defaultModel, for: ProviderID(rawValue: stored.id))
            if selectedRaw == ProviderID.legacyCustom.rawValue {
                selectedProviderID = ProviderID(rawValue: stored.id)
            }
        }
        defaults.set(true, forKey: Keys.migratedLegacyCustom)
    }

    private static func loadCustomProviders(from defaults: UserDefaults) -> [StoredCustomProvider] {
        guard let data = defaults.data(forKey: Keys.customProviders) else { return [] }
        return (try? JSONDecoder().decode([StoredCustomProvider].self, from: data)) ?? []
    }

    private static func loadAllPromptPresets(from defaults: UserDefaults) -> [PromptPreset] {
        if let data = defaults.data(forKey: Keys.promptPresets),
           let decoded = try? JSONDecoder().decode([PromptPreset].self, from: data) {
            return decoded
        }
        let legacy: [PromptPreset]
        if let data = defaults.data(forKey: Keys.customPromptPresets),
           let decoded = try? JSONDecoder().decode([PromptPreset].self, from: data) {
            legacy = decoded
        } else {
            legacy = []
        }
        return BuiltInPromptPresets.all + legacy
    }

    private static func loadWritingStyle(from defaults: UserDefaults) -> WritingStyleConfig {
        guard let data = defaults.data(forKey: Keys.writingStyle),
              let decoded = try? JSONDecoder().decode(WritingStyleConfig.self, from: data) else {
            return WritingStyleConfig()
        }
        return decoded
    }

    private func uniqueModels(_ models: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for model in models {
            let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, seen.insert(trimmed).inserted {
                result.append(trimmed)
            }
        }
        return result
    }
}
