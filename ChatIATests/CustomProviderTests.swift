import XCTest
@testable import ChatIA

final class CustomProviderTests: XCTestCase {
    func testStoredCustomProviderRoundTrip() throws {
        let stored = StoredCustomProvider(
            id: "local-ollama",
            name: "Ollama",
            format: .openAICompatible,
            baseURL: "http://127.0.0.1:11434/v1",
            defaultModel: "llama3.2",
            models: ["llama3.2", "mistral"],
            apiKeyOptional: true
        )
        let data = try JSONEncoder().encode(stored)
        let decoded = try JSONDecoder().decode(StoredCustomProvider.self, from: data)
        XCTAssertEqual(decoded, stored)
        XCTAssertEqual(decoded.asProfile().presetModels, ["llama3.2", "mistral"])
        XCTAssertTrue(decoded.asProfile().apiKeyOptional)
    }

    func testCustomAnthropicProviderUsesMessagesFormat() {
        let profile = ProviderCatalog.makeCustom(
            name: "Claude local",
            format: .anthropicMessages,
            baseURL: "http://192.168.1.20:8080/v1",
            defaultModel: "claude-compatible",
            models: ["claude-compatible"],
            apiKeyOptional: true
        )
        XCTAssertEqual(profile.format, .anthropicMessages)
        XCTAssertEqual(profile.apiKeyPlaceholder, "sk-ant-...")
        XCTAssertTrue(profile.allowsCustomBaseURL)
    }

    func testBuiltInPromptPresetsAreSpanishAndComplete() {
        let names = BuiltInPromptPresets.all.map(\.name)
        XCTAssertEqual(names, [
            "Asistente directo",
            "Ingeniero iOS / Código",
            "Redactor claro",
            "Investigador con fuentes",
            "Resumen ejecutivo",
            "Crítico honesto"
        ])
        XCTAssertTrue(BuiltInPromptPresets.all.allSatisfy(\.isBuiltIn))
        XCTAssertTrue(BuiltInPromptPresets.all.allSatisfy { !$0.prompt.isEmpty })
        XCTAssertTrue(BuiltInPromptPresets.all.contains(where: { $0.webSearchPreferred == true }))
        XCTAssertTrue(BuiltInPromptPresets.all.contains(where: { $0.temperature == 0.2 }))
    }
}
