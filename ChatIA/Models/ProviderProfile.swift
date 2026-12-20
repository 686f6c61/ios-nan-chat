import Foundation

enum AppBranding {
    static let displayName = "NaN Chat"
    static let subtitle = "Tu asistente IA personal"
    static let studioName = "Helmcode"
    static let authorHandle = "@686f6c61"
    static let authorURL = URL(string: "https://github.com/686f6c61")!
    static var versionFooter: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        return "v\(version) · by Helmcode"
    }
}

enum APIFormat: String, Codable, CaseIterable, Sendable, Identifiable {
    case openAICompatible
    case anthropicMessages

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAICompatible: return "OpenAI compatible"
        case .anthropicMessages: return "Anthropic Messages"
        }
    }
}

struct ProviderID: Hashable, Codable, Sendable, Identifiable, RawRepresentable {
    var rawValue: String

    init(rawValue: String) {
        self.rawValue = rawValue
    }

    var id: String { rawValue }

    static let nanBuilders = ProviderID(rawValue: "nanBuilders")
    static let openAI = ProviderID(rawValue: "openai")
    static let anthropic = ProviderID(rawValue: "anthropic")
    static let legacyCustom = ProviderID(rawValue: "custom")

    static let builtInCases: [ProviderID] = [
        .nanBuilders, .openAI, .anthropic
    ]

    var isBuiltIn: Bool {
        Self.builtInCases.contains(self)
    }
}

struct ProviderProfile: Equatable, Sendable, Identifiable, Codable {
    var id: ProviderID
    var displayName: String
    var format: APIFormat
    var defaultBaseURL: String
    var defaultModel: String
    var presetModels: [String]
    var apiKeyPlaceholder: String
    var allowsCustomBaseURL: Bool
    var requiresAPIKey: Bool
    var apiKeyOptional: Bool
    var isBuiltIn: Bool

    var highlightedModels: [String] {
        presetModels.filter { $0.localizedCaseInsensitiveContains("abliterated") }
    }

    var allModels: [String] { presetModels }
}

enum ProviderKeychain {
    static func account(for provider: ProviderID) -> String {
        "apiKey.\(provider.rawValue)"
    }
}

enum ProviderCatalog {
    static let nanBuilders = ProviderProfile(
        id: .nanBuilders,
        displayName: "NaN Builders",
        format: .openAICompatible,
        defaultBaseURL: "https://api.nan.builders/v1",
        defaultModel: "deepseek-v4-flash",
        presetModels: [
            "deepseek-v4-flash",
            "deepseek-v4-pro",
            "glm5.3",
            "glm5.3-flash",
            "glm5.4",
            "kimi-k3.1-pro",
            "qwen3.8-flash",
            "qwen3.8-max",
            "qwen4-max",
            "qwen3.6",
            "qwen4-35b-a3b",
            "claude-sonnet-5-5",
            "claude-opus-5-5",
            "claude-haiku-5-5",
            "gpt-6.1-terra",
            "gpt-6.1-sol",
            "gpt-6-astra",
            "mimo-v2.6-flash",
            "gemma4",
            "hy4",
            "hy4-flash"
        ],
        apiKeyPlaceholder: "sk-...",
        allowsCustomBaseURL: false,
        requiresAPIKey: true,
        apiKeyOptional: false,
        isBuiltIn: true
    )

    static let openAI = ProviderProfile(
        id: .openAI,
        displayName: "OpenAI",
        format: .openAICompatible,
        defaultBaseURL: "https://api.openai.com/v1",
        defaultModel: "gpt-6.2-sol",
        presetModels: [
            "gpt-6.3-astra",
            "gpt-6.2-sol",
            "gpt-6.1-terra",
            "gpt-6-luna",
            "gpt-oss-120b"
        ],
        apiKeyPlaceholder: "sk-...",
        allowsCustomBaseURL: false,
        requiresAPIKey: true,
        apiKeyOptional: false,
        isBuiltIn: true
    )

    static let anthropic = ProviderProfile(
        id: .anthropic,
        displayName: "Claude (Anthropic)",
        format: .anthropicMessages,
        defaultBaseURL: "https://api.anthropic.com/v1",
        defaultModel: "claude-sonnet-5-5",
        presetModels: [
            "claude-opus-5-5",
            "claude-sonnet-5-5",
            "claude-haiku-5-5",
            "claude-fable-5-2"
        ],
        apiKeyPlaceholder: "sk-ant-...",
        allowsCustomBaseURL: false,
        requiresAPIKey: true,
        apiKeyOptional: false,
        isBuiltIn: true
    )

    static let builtIn: [ProviderProfile] = [
        nanBuilders, openAI, anthropic
    ]

    static func builtInProfile(for id: ProviderID) -> ProviderProfile? {
        builtIn.first { $0.id == id }
    }

    static func profile(for id: ProviderID, customProviders: [ProviderProfile] = []) -> ProviderProfile {
        if let builtIn = builtInProfile(for: id) {
            return builtIn
        }
        if let custom = customProviders.first(where: { $0.id == id }) {
            return custom
        }
        return nanBuilders
    }

    static func profile(forRawValue raw: String?, customProviders: [ProviderProfile] = []) -> ProviderProfile {
        guard let raw, !raw.isEmpty else { return nanBuilders }
        return profile(for: ProviderID(rawValue: raw), customProviders: customProviders)
    }

    static func makeCustom(
        id: ProviderID = ProviderID(rawValue: UUID().uuidString),
        name: String,
        format: APIFormat,
        baseURL: String,
        defaultModel: String,
        models: [String],
        apiKeyOptional: Bool
    ) -> ProviderProfile {
        ProviderProfile(
            id: id,
            displayName: name,
            format: format,
            defaultBaseURL: BaseURLNormalizer.normalize(baseURL),
            defaultModel: defaultModel,
            presetModels: models,
            apiKeyPlaceholder: format == .anthropicMessages ? "sk-ant-..." : "sk-...",
            allowsCustomBaseURL: true,
            requiresAPIKey: !apiKeyOptional,
            apiKeyOptional: apiKeyOptional,
            isBuiltIn: false
        )
    }
}

enum ModelPresets {
    static var common: [String] { ProviderCatalog.openAI.presetModels }

    static func supportsTemperature(_ model: String) -> Bool {
        let id = model.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let bare = id.split(separator: "/").last.map(String.init) ?? id
        if bare.hasPrefix("o1") || bare.hasPrefix("o3") || bare.hasPrefix("o4") {
            return false
        }
        if bare.contains("reasoner") {
            return false
        }
        return true
    }
}

struct CustomProviderDraft: Equatable, Sendable {
    var name: String = ""
    var format: APIFormat = .openAICompatible
    var baseURL: String = "http://127.0.0.1:11434/v1"
    var defaultModel: String = ""
    var models: [String] = []
    var apiKeyOptional: Bool = true
}

struct StoredCustomProvider: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var name: String
    var format: APIFormat
    var baseURL: String
    var defaultModel: String
    var models: [String]
    var apiKeyOptional: Bool

    func asProfile() -> ProviderProfile {
        ProviderCatalog.makeCustom(
            id: ProviderID(rawValue: id),
            name: name,
            format: format,
            baseURL: baseURL,
            defaultModel: defaultModel,
            models: models,
            apiKeyOptional: apiKeyOptional
        )
    }
}
