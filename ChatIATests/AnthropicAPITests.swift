import XCTest
@testable import ChatIA

final class AnthropicAPITests: XCTestCase {
    func testMessagesRequestUsesNativeAnthropicShape() throws {
        let data = try AnthropicPayloadBuilder.encodeRequest(
            model: "claude-sonnet-5-5",
            systemPrompt: "Responde en español.",
            temperature: 0.4,
            stream: true,
            turns: [
                ChatTurn(role: .user, text: "Hola", imageJPEGBase64: ["ZmFrZQ=="])
            ]
        )

        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["model"] as? String, "claude-sonnet-5-5")
        XCTAssertEqual(json["max_tokens"] as? Int, 8192)
        XCTAssertEqual(json["stream"] as? Bool, true)
        XCTAssertEqual(json["system"] as? String, "Responde en español.")
        XCTAssertEqual(json["temperature"] as? Double, 0.4)

        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.count, 1)
        XCTAssertEqual(messages[0]["role"] as? String, "user")
        let parts = try XCTUnwrap(messages[0]["content"] as? [[String: Any]])
        XCTAssertEqual(parts[0]["type"] as? String, "text")
        XCTAssertEqual(parts[1]["type"] as? String, "image")
        let source = try XCTUnwrap(parts[1]["source"] as? [String: Any])
        XCTAssertEqual(source["type"] as? String, "base64")
        XCTAssertEqual(source["media_type"] as? String, "image/jpeg")
        XCTAssertEqual(source["data"] as? String, "ZmFrZQ==")
    }

    func testDocumentBlocksAreInjectedIntoAnthropicText() throws {
        let block = DocumentTextProcessor.wrapForPrompt(filename: "notas.md", text: "Contenido")
        let data = try AnthropicPayloadBuilder.encodeRequest(
            model: "claude-haiku-5-5",
            systemPrompt: nil,
            temperature: nil,
            stream: true,
            turns: [ChatTurn(role: .user, text: "Resume", documentBlocks: [block])]
        )
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        let content = try XCTUnwrap(messages[0]["content"] as? String)
        XCTAssertTrue(content.contains("[Documento: notas.md]"))
        XCTAssertTrue(content.contains("Contenido"))
        XCTAssertNil(json["system"])
    }

    func testParsesTextAndThinkingDeltas() {
        let thinking = """
        {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"Voy a revisar"}}
        """
        let text = """
        {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"Hola"}}
        """
        XCTAssertEqual(AnthropicStreamDecoder.decode(payload: thinking), .events([.reasoning("Voy a revisar")]))
        XCTAssertEqual(AnthropicStreamDecoder.decode(payload: text), .events([.text("Hola")]))
        XCTAssertEqual(AnthropicStreamDecoder.decode(payload: "{\"type\":\"message_stop\"}"), .stop)
    }

    func testParsesAnthropicErrorEvent() {
        let payload = """
        {"type":"error","error":{"type":"overloaded_error","message":"Servicio saturado"}}
        """
        XCTAssertEqual(AnthropicStreamDecoder.decode(payload: payload), .error("Servicio saturado"))
    }
}
