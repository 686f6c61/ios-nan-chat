import XCTest
@testable import ChatIA

final class ProviderProfileTests: XCTestCase {
    func testAppBrandingUsesFinalName() {
        XCTAssertEqual(AppBranding.displayName, "NaN Chat")
        XCTAssertEqual(AppBranding.subtitle, "Tu asistente IA personal")
        XCTAssertEqual(AppBranding.studioName, "Helmcode")
        XCTAssertTrue(AppBranding.versionFooter.hasPrefix("v"))
        XCTAssertTrue(AppBranding.versionFooter.contains("Helmcode"))
    }

    func testNanBuildersProfile() {
        let profile = ProviderCatalog.nanBuilders
        XCTAssertEqual(profile.displayName, "NaN Builders")
        XCTAssertEqual(profile.defaultBaseURL, "https://api.nan.builders/v1")
        XCTAssertEqual(profile.defaultModel, "deepseek-v4-flash")
        XCTAssertEqual(profile.apiKeyPlaceholder, "sk-...")
        XCTAssertFalse(profile.allowsCustomBaseURL)
        XCTAssertEqual(profile.format, .openAICompatible)
        XCTAssertEqual(profile.presetModels.first, "deepseek-v4-flash")
        XCTAssertTrue(profile.presetModels.contains("deepseek-v4-pro"))
        XCTAssertTrue(profile.presetModels.contains("glm5.3"))
        XCTAssertTrue(profile.presetModels.contains("qwen4-max"))
        XCTAssertTrue(profile.presetModels.contains("claude-opus-5-5"))
        XCTAssertTrue(profile.presetModels.contains("gpt-6.1-terra"))
        XCTAssertTrue(profile.presetModels.contains("hy4-flash"))
        XCTAssertEqual(profile.presetModels.count, 21)
    }


    func testOpenAIAndAnthropicProfiles() {
        XCTAssertEqual(ProviderCatalog.openAI.defaultBaseURL, "https://api.openai.com/v1")
        XCTAssertEqual(ProviderCatalog.openAI.defaultModel, "gpt-6.2-sol")
        XCTAssertEqual(
            ProviderCatalog.openAI.presetModels,
            ["gpt-6.3-astra", "gpt-6.2-sol", "gpt-6.1-terra", "gpt-6-luna", "gpt-oss-120b"]
        )

        XCTAssertEqual(ProviderCatalog.anthropic.format, .anthropicMessages)
        XCTAssertEqual(ProviderCatalog.anthropic.defaultBaseURL, "https://api.anthropic.com/v1")
        XCTAssertEqual(ProviderCatalog.anthropic.defaultModel, "claude-sonnet-5-5")
        XCTAssertEqual(
            ProviderCatalog.anthropic.presetModels,
            ["claude-opus-5-5", "claude-sonnet-5-5", "claude-haiku-5-5", "claude-fable-5-2"]
        )

        XCTAssertEqual(ProviderCatalog.builtIn.map(\.id), [.nanBuilders, .openAI, .anthropic])
    }

    func testCustomProviderFactoryKeepsOptionalKeyAndModels() {
        let profile = ProviderCatalog.makeCustom(
            name: "Ollama",
            format: .openAICompatible,
            baseURL: "http://127.0.0.1:11434/v1/",
            defaultModel: "llama3.2",
            models: ["llama3.2", "qwen3"],
            apiKeyOptional: true
        )
        XCTAssertEqual(profile.displayName, "Ollama")
        XCTAssertEqual(profile.defaultBaseURL, "http://127.0.0.1:11434/v1")
        XCTAssertTrue(profile.apiKeyOptional)
        XCTAssertFalse(profile.requiresAPIKey)
        XCTAssertFalse(profile.isBuiltIn)
        XCTAssertEqual(profile.presetModels, ["llama3.2", "qwen3"])
    }

    func testEachBuiltInProviderHasADistinctKeychainAccount() {
        let accounts = ProviderID.builtInCases.map { ProviderKeychain.account(for: $0) }
        XCTAssertEqual(Set(accounts).count, ProviderID.builtInCases.count)
        XCTAssertEqual(ProviderKeychain.account(for: .nanBuilders), "apiKey.nanBuilders")
        XCTAssertEqual(ProviderKeychain.account(for: .openAI), "apiKey.openai")
        XCTAssertEqual(ProviderKeychain.account(for: .anthropic), "apiKey.anthropic")
    }

    func testCatalogLookupAndDefaultProvider() {
        XCTAssertEqual(ProviderCatalog.profile(forRawValue: nil).id, .nanBuilders)
        XCTAssertEqual(ProviderCatalog.profile(for: .openAI).defaultModel, "gpt-6.2-sol")
        let customOllama = [
            StoredCustomProvider(
                id: "custom-ollama",
                name: "Ollama",
                format: .openAICompatible,
                baseURL: "http://localhost:11434/v1",
                defaultModel: "qwen3:32b",
                models: ["qwen3:32b"],
                apiKeyOptional: true
            ).asProfile()
        ]
        XCTAssertEqual(
            ProviderCatalog.profile(for: ProviderID(rawValue: "custom-ollama"), customProviders: customOllama).defaultModel,
            "qwen3:32b"
        )
    }

    func testProfilesOnlyDeclareKeyPlaceholders() {
        XCTAssertEqual(ProviderCatalog.nanBuilders.apiKeyPlaceholder, "sk-...")
        XCTAssertFalse(ProviderCatalog.nanBuilders.defaultBaseURL.contains("sk-"))
        XCTAssertFalse(ProviderCatalog.anthropic.defaultBaseURL.contains("sk-ant-"))
    }

    func testTemperatureSupportForReasoningFamilies() {
        XCTAssertFalse(ModelPresets.supportsTemperature("o3-mini"))
        XCTAssertFalse(ModelPresets.supportsTemperature("openai/o1"))
        XCTAssertFalse(ModelPresets.supportsTemperature("deepseek-reasoner"))
        XCTAssertTrue(ModelPresets.supportsTemperature("gpt-6.2-sol"))
        XCTAssertTrue(ModelPresets.supportsTemperature("claude-sonnet-5-5"))
    }
}
