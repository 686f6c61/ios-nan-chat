import SwiftData
import XCTest
@testable import ChatIA

final class SecurityAndModelsTests: XCTestCase {
    private func makeIsolatedDefaults() -> UserDefaults {
        let suite = "dev.686f6c61.nanchat.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    // MARK: - 1. Model Visibility

    func testModelVisibilityHideShowBulkAndAlwaysInclude() {
        let defaults = makeIsolatedDefaults()
        let store = SettingsStore(defaults: defaults)
        let providerKey = ProviderID.nanBuilders.rawValue
        let all = ["deepseek-v4-flash", "deepseek-v4-pro", "glm5.3", "qwen4-max"]

        XCTAssertFalse(store.isModelHidden("glm5.3", for: providerKey))
        store.setModelHidden("glm5.3", hidden: true, for: providerKey)
        XCTAssertTrue(store.isModelHidden("glm5.3", for: providerKey))

        let visible1 = store.visibleModels(from: all, for: providerKey, alwaysInclude: "deepseek-v4-flash")
        XCTAssertEqual(visible1, ["deepseek-v4-flash", "deepseek-v4-pro", "qwen4-max"])

        // alwaysInclude keeps active model visible even if marked hidden
        let visibleWithHiddenCurrent = store.visibleModels(from: all, for: providerKey, alwaysInclude: "glm5.3")
        XCTAssertTrue(visibleWithHiddenCurrent.contains("glm5.3"))

        // Bulk hide except current
        store.hideAllModels(all, except: "deepseek-v4-pro", for: providerKey)
        let visibleAfterBulkHide = store.visibleModels(from: all, for: providerKey, alwaysInclude: "deepseek-v4-pro")
        XCTAssertEqual(visibleAfterBulkHide, ["deepseek-v4-pro"])

        // Persistence round-trip
        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertTrue(reloaded.isModelHidden("glm5.3", for: providerKey))
        XCTAssertFalse(reloaded.isModelHidden("deepseek-v4-pro", for: providerKey))

        // Show all
        reloaded.showAllModels(for: providerKey)
        XCTAssertEqual(reloaded.visibleModels(from: all, for: providerKey, alwaysInclude: nil), all)
    }

    // MARK: - 2. Endpoint URL Security Validation

    func testSecurityGuardValidateEndpointURL() {
        XCTAssertNoThrow(try SecurityGuard.validateEndpointURL(URL(string: "https://api.nan.builders/v1/chat/completions")!))
        XCTAssertNoThrow(try SecurityGuard.validateEndpointURL(URL(string: "http://localhost:11434/v1/models")!))
        XCTAssertNoThrow(try SecurityGuard.validateEndpointURL(URL(string: "http://127.0.0.1:1234/v1/chat/completions")!))
        XCTAssertNoThrow(try SecurityGuard.validateEndpointURL(URL(string: "http://macbook.local:11434/v1/models")!))

        XCTAssertThrowsError(try SecurityGuard.validateEndpointURL(URL(string: "http://evil.com/v1/chat/completions")!)) { error in
            XCTAssertEqual(error as? APIClientError, .insecureEndpoint)
        }
        XCTAssertThrowsError(try SecurityGuard.validateEndpointURL(URL(string: "ftp://example.com/v1")!)) { error in
            XCTAssertEqual(error as? APIClientError, .invalidBaseURL)
        }
    }

    // MARK: - 3. Secret Redaction & Fingerprint

    func testSecurityGuardRedactsCommonAPIKeyPatterns() {
        let input = "Error con Bearer superSecretToken123, sk-1234567890abcdef, lrsk-abcdef123456, sk-ant-api03-1234567890, tvly-9876543210ab en servidor."
        let redacted = SecurityGuard.redactSecrets(in: input)

        XCTAssertFalse(redacted.contains("superSecretToken123"))
        XCTAssertFalse(redacted.contains("sk-1234567890abcdef"))
        XCTAssertFalse(redacted.contains("lrsk-abcdef123456"))
        XCTAssertFalse(redacted.contains("sk-ant-api03-1234567890"))
        XCTAssertFalse(redacted.contains("tvly-9876543210ab"))
        XCTAssertTrue(redacted.contains("Error con Bearer [CLAVE OCULTA]"))
        XCTAssertTrue(redacted.contains("en servidor."))

        XCTAssertNil(SecurityGuard.maskedFingerprint(for: ""))
        XCTAssertEqual(SecurityGuard.maskedFingerprint(for: "sk-abcdefgh1234"), "Guardada en Llavero (••••1234)")
    }

    // MARK: - 4. Redirect Header Stripping

    func testSecureRedirectDelegateStripsSensitiveHeadersOnCrossHostRedirect() {
        var original = URLRequest(url: URL(string: "https://api.nan.builders/v1/models")!)
        original.setValue("Bearer secret-token", forHTTPHeaderField: "Authorization")
        original.setValue("sk-ant-secret", forHTTPHeaderField: "x-api-key")
        original.setValue("application/json", forHTTPHeaderField: "Accept")

        var crossHostProposed = URLRequest(url: URL(string: "https://attacker.example/steal")!)
        crossHostProposed.allHTTPHeaderFields = original.allHTTPHeaderFields

        let sanitized = SecureRedirectDelegate.sanitizedRedirectRequest(from: original, to: crossHostProposed)
        XCTAssertNil(sanitized.value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(sanitized.value(forHTTPHeaderField: "x-api-key"))
        XCTAssertEqual(sanitized.value(forHTTPHeaderField: "Accept"), "application/json")

        // Same-host HTTPS redirect preserves headers
        var sameHostProposed = URLRequest(url: URL(string: "https://api.nan.builders/v2/models")!)
        sameHostProposed.allHTTPHeaderFields = original.allHTTPHeaderFields
        let kept = SecureRedirectDelegate.sanitizedRedirectRequest(from: original, to: sameHostProposed)
        XCTAssertEqual(kept.value(forHTTPHeaderField: "Authorization"), "Bearer secret-token")
    }


    // MARK: - 6. Backup Filename, Model Visibility Round-Trip & Zero API Keys

    @MainActor
    func testBackupIncludesHiddenModelsAndCustomProvidersWithoutAPIKeys() throws {
        XCTAssertTrue(BackupService.defaultFilename().hasPrefix("nan-chat-backup-"))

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
        let targetContainer = try ModelContainer(for: schema, configurations: [ModelConfiguration(isStoredInMemoryOnly: true)])

        let sourceDefaults = makeIsolatedDefaults()
        let sourceSettings = SettingsStore(defaults: sourceDefaults)
        sourceSettings.setModelHidden("glm5.3", hidden: true, for: .nanBuilders)
        sourceSettings.setModelHidden("hy4", hidden: true, for: .nanBuilders)
        sourceSettings.appSwitcherPrivacyEnabled = true
        sourceSettings.upsertCustomProvider(
            StoredCustomProvider(
                id: "my-ollama",
                name: "Mi Ollama",
                format: .openAICompatible,
                baseURL: "http://127.0.0.1:11434/v1",
                defaultModel: "llama3.2",
                models: ["llama3.2"],
                apiKeyOptional: true
            ),
            apiKey: ""
        )

        let backup = BackupService.exportBackup(context: sourceContainer.mainContext, settings: sourceSettings)
        let data = try BackupService.encode(backup)
        let json = String(data: data, encoding: .utf8) ?? ""
        XCTAssertFalse(json.contains("sk-"))
        XCTAssertFalse(json.contains("lrsk-"))
        XCTAssertFalse(json.contains("tvly-"))

        let decoded = try BackupService.decode(data)
        let targetDefaults = makeIsolatedDefaults()
        let targetSettings = SettingsStore(defaults: targetDefaults)
        _ = try BackupService.importBackup(decoded, into: targetContainer.mainContext, settings: targetSettings)

        XCTAssertTrue(targetSettings.isModelHidden("glm5.3", for: .nanBuilders))
        XCTAssertTrue(targetSettings.isModelHidden("hy4", for: .nanBuilders))
        XCTAssertTrue(targetSettings.customProviders.contains { $0.id == "my-ollama" && $0.name == "Mi Ollama" })
    }

    // MARK: - 7. URL Scheme Accepts Both Legacy and NaN Chat Schemes

    @MainActor
    func testAppActionRouterAcceptsNanChatScheme() {
        let router = AppActionRouter.shared
        router.handleURL(URL(string: "nanchat://voice")!)
        XCTAssertEqual(router.consumeAction(), .startVoiceChat)
        router.handleURL(URL(string: "nanchat://temporary")!)
        XCTAssertEqual(router.consumeAction(), .openTemporaryChat)
    }
}
