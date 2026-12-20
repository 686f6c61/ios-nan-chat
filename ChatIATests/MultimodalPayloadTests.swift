import XCTest
@testable import ChatIA

final class MultimodalPayloadTests: XCTestCase {
    func testTextOnlyUserMessageEncodesAsString() throws {
        let data = try ChatPayloadBuilder.encodeRequest(
            model: "gpt-4o-mini",
            systemPrompt: "Sé breve.",
            temperature: 0.4,
            stream: true,
            turns: [ChatTurn(role: .user, text: "Hola")]
        )

        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["model"] as? String, "gpt-4o-mini")
        XCTAssertEqual(json["stream"] as? Bool, true)
        XCTAssertEqual(json["temperature"] as? Double, 0.4)

        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.count, 2)
        XCTAssertEqual(messages[0]["role"] as? String, "system")
        XCTAssertEqual(messages[0]["content"] as? String, "Sé breve.")
        XCTAssertEqual(messages[1]["role"] as? String, "user")
        XCTAssertEqual(messages[1]["content"] as? String, "Hola")
    }

    func testVisionMessageEncodesTextAndImageURLParts() throws {
        let base64 = "ZmFrZS1qcGVn"
        let data = try ChatPayloadBuilder.encodeRequest(
            model: "gpt-4o",
            systemPrompt: nil,
            temperature: 0.7,
            stream: true,
            turns: [
                ChatTurn(role: .user, text: "¿Qué hay en la foto?", imageJPEGBase64: [base64, "c2VndW5kYQ=="])
            ]
        )

        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.count, 1)

        let parts = try XCTUnwrap(messages[0]["content"] as? [[String: Any]])
        XCTAssertEqual(parts.count, 3)
        XCTAssertEqual(parts[0]["type"] as? String, "text")
        XCTAssertEqual(parts[0]["text"] as? String, "¿Qué hay en la foto?")

        XCTAssertEqual(parts[1]["type"] as? String, "image_url")
        let firstImage = try XCTUnwrap(parts[1]["image_url"] as? [String: Any])
        XCTAssertEqual(firstImage["url"] as? String, "data:image/jpeg;base64,\(base64)")

        XCTAssertEqual(parts[2]["type"] as? String, "image_url")
        let secondImage = try XCTUnwrap(parts[2]["image_url"] as? [String: Any])
        XCTAssertEqual(secondImage["url"] as? String, "data:image/jpeg;base64,c2VndW5kYQ==")
    }

    func testImageOnlyMessageOmitsEmptyTextPart() throws {
        let message = ChatPayloadBuilder.userMessage(
            from: ChatTurn(role: .user, text: "   ", imageJPEGBase64: ["abc"])
        )
        guard case .parts(let parts) = message.content else {
            return XCTFail("El contenido multimodal debe ser un array")
        }
        XCTAssertEqual(parts.count, 1)
        XCTAssertEqual(parts[0].type, "image_url")
        XCTAssertEqual(parts[0].imageURL?.url, "data:image/jpeg;base64,abc")
    }

    func testReasoningModelsOmitTemperature() throws {
        let data = try ChatPayloadBuilder.encodeRequest(
            model: "o3-mini",
            systemPrompt: nil,
            temperature: 1.2,
            stream: false,
            turns: [ChatTurn(role: .user, text: "Ping")]
        )
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNil(json["temperature"])
        XCTAssertEqual(json["stream"] as? Bool, false)
    }
}
