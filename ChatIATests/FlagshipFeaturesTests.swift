import Foundation
import XCTest
@testable import ChatIA

final class FlagshipFeaturesTests: XCTestCase {
    func testOpenAIUsageChunkDecoding() {
        let payload = #"{"choices":[],"usage":{"prompt_tokens":120,"completion_tokens":45,"total_tokens":165}}"#
        let events = OpenAIReasoningDecoder.events(from: payload)
        XCTAssertEqual(events, [.usage(TokenUsage(promptTokens: 120, completionTokens: 45, isEstimated: false))])
    }

    func testAnthropicUsageDecoding() {
        let startPayload = #"{"type":"message_start","message":{"usage":{"input_tokens":340,"output_tokens":1}}}"#
        let deltaPayload = #"{"type":"message_delta","usage":{"output_tokens":88}}"#

        XCTAssertEqual(
            AnthropicStreamDecoder.decode(payload: startPayload),
            .events([.usage(TokenUsage(promptTokens: 340, completionTokens: 0, isEstimated: false))])
        )
        XCTAssertEqual(
            AnthropicStreamDecoder.decode(payload: deltaPayload),
            .events([.usage(TokenUsage(promptTokens: 0, completionTokens: 88, isEstimated: false))])
        )
    }

    func testTokenUsageEstimationAndFormatter() {
        let est = TokenUsage.estimate(promptChars: 400, completionChars: 200)
        XCTAssertEqual(est.promptTokens, 100)
        XCTAssertEqual(est.completionTokens, 50)
        XCTAssertEqual(est.totalTokens, 150)
        XCTAssertTrue(est.isEstimated)

        XCTAssertEqual(TokenFormatter.compact(840), "840 tok")
        XCTAssertEqual(TokenFormatter.compact(1_250), "1.2k tok")
        XCTAssertEqual(TokenFormatter.compact(1_500_000), "1.5M tok")
    }

    func testProjectFolderReferenceDocsRoundTrip() {
        let folder = ProjectFolder(name: "Contabo", icon: "server.rack", colorHex: "#007AFF", systemPrompt: "Usa Docker.")
        let doc = ProjectReferenceDocument(
            filename: "compose.yml",
            fileExtension: "yml",
            characterCount: 32,
            extractedText: "services:\n  web:\n    image: nginx"
        )
        folder.referenceDocs = [doc]
        XCTAssertEqual(folder.referenceDocs.count, 1)
        XCTAssertEqual(folder.referenceDocs.first?.filename, "compose.yml")
    }

    func testResolvedSystemPromptInjectsProjectAndMemories() {
        let suiteName = "FlagshipFeaturesTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.memoryEnabled = true

        let conv = Conversation(title: "Test", a2uiEnabledOverride: false, webSearchEnabledOverride: false)
        let project = ProjectFolder(name: "App iOS", systemPrompt: "Responde solo con SwiftUI.")
        let mem1 = MemoryItem(content: "Vivo en Sevilla", category: "Perfil", isEnabled: true)
        let mem2 = MemoryItem(content: "Oculto", category: "General", isEnabled: false)

        let prompt = settings.resolvedSystemPrompt(for: conv, project: project, memories: [mem1, mem2], includeMemory: true)
        XCTAssertTrue(prompt.contains("App iOS"))
        XCTAssertTrue(prompt.contains("Responde solo con SwiftUI."))
        XCTAssertTrue(prompt.contains("Vivo en Sevilla"))
        XCTAssertFalse(prompt.contains("Oculto"))

        let tempPrompt = settings.resolvedSystemPrompt(for: conv, project: nil, memories: [mem1], includeMemory: false)
        XCTAssertFalse(tempPrompt.contains("Vivo en Sevilla"))
    }

    @MainActor
    func testAppActionRouterURLHandling() {
        let router = AppActionRouter.shared
        router.handleURL(URL(string: "chat686f6c61://voice")!)
        XCTAssertEqual(router.consumeAction(), .startVoiceChat)

        router.handleURL(URL(string: "chat686f6c61://temporary")!)
        XCTAssertEqual(router.consumeAction(), .openTemporaryChat)

        router.handleURL(URL(string: "chat686f6c61://new?prompt=Hola&autosend=1")!)
        XCTAssertEqual(router.consumeAction(), .newChat(prompt: "Hola", autoSend: true))

        router.handleURL(URL(string: "chat686f6c61://share?url=https://686f6c61.dev&text=Mira")!)
        XCTAssertEqual(router.consumeAction(), .sharedPayload(text: "Mira", url: "https://686f6c61.dev", fromPasteboard: false))
    }
}
