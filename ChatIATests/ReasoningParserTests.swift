import XCTest
@testable import ChatIA

final class ReasoningParserTests: XCTestCase {
    func testOpenAIReasoningContentAndReasoningFields() {
        let contentPayload = """
        {"choices":[{"delta":{"reasoning_content":"Paso 1","content":""}}]}
        """
        let reasoningPayload = """
        {"choices":[{"delta":{"reasoning":"Pienso","content":"Hola"}}]}
        """
        XCTAssertEqual(OpenAIReasoningDecoder.events(from: contentPayload), [.reasoning("Paso 1")])
        XCTAssertEqual(OpenAIReasoningDecoder.events(from: reasoningPayload), [.reasoning("Pienso"), .text("Hola")])
    }

    func testThinkTagsAreSplitFromVisibleAnswer() {
        let split = ThinkTagSplitter.split("<think>razonar primero</think>\nRespuesta final")
        XCTAssertEqual(split.reasoning, "razonar primero")
        XCTAssertEqual(split.visible.trimmingCharacters(in: .whitespacesAndNewlines), "Respuesta final")
        XCTAssertFalse(split.isInsideThink)
    }

    func testUnclosedThinkTagHidesPartialReasoningFromVisibleText() {
        let split = ThinkTagSplitter.split("Antes <think>todavía pensando")
        XCTAssertEqual(split.visible, "Antes ")
        XCTAssertEqual(split.reasoning, "todavía pensando")
        XCTAssertTrue(split.isInsideThink)
    }
}
