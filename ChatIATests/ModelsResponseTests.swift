import XCTest
@testable import ChatIA

final class ModelsResponseTests: XCTestCase {
    func testDecodesOpenAIModelsEnvelope() throws {
        let json = """
        {
          "object": "list",
          "data": [
            {"id": "gpt-4o", "object": "model", "owned_by": "openai"},
            {"id": "gpt-4o-mini", "object": "model", "owned_by": "openai"},
            {"id": "gpt-4o", "object": "model", "owned_by": "openai"}
          ]
        }
        """.data(using: .utf8)!

        let decoded = try ModelsListResponse.decode(from: json)
        XCTAssertEqual(decoded.ids, ["gpt-4o", "gpt-4o-mini"])
    }

    func testDecodesNamedModelsEnvelope() throws {
        let json = """
        {
          "models": [
            {"name": "llama3.2"},
            {"id": "mistral"}
          ]
        }
        """.data(using: .utf8)!

        let decoded = try ModelsListResponse.decode(from: json)
        XCTAssertEqual(decoded.ids, ["llama3.2", "mistral"])
    }

    func testDecodesTopLevelArray() throws {
        let json = """
        [
          {"id": "local-model"},
          {"model": "backup-model"}
        ]
        """.data(using: .utf8)!

        let decoded = try ModelsListResponse.decode(from: json)
        XCTAssertEqual(decoded.ids, ["local-model", "backup-model"])
    }

    func testRejectsUnrecognizedPayload() {
        let json = Data("{\"ok\":true}".utf8)
        XCTAssertThrowsError(try ModelsListResponse.decode(from: json)) { error in
            XCTAssertEqual(error as? ModelsDecodingError, .unrecognizedFormat)
        }
    }
}
