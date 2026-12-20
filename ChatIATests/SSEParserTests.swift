import XCTest
@testable import ChatIA

final class SSEParserTests: XCTestCase {
    func testParsesCompleteEventAndDone() {
        var parser = SSEParser()
        let events = parser.append("data: {\"choices\":[{\"delta\":{\"content\":\"Hola\"}}]}\n\ndata: [DONE]\n")

        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events[0], .data("{\"choices\":[{\"delta\":{\"content\":\"Hola\"}}]}"))
        XCTAssertEqual(events[1], .done)
        XCTAssertEqual(ChatStreamDecoder.deltaText(from: "{\"choices\":[{\"delta\":{\"content\":\"Hola\"}}]}"), "Hola")
    }

    func testReassemblesChunksSplitMidLine() {
        var parser = SSEParser()

        XCTAssertTrue(parser.append("data: {\"cho").isEmpty)
        XCTAssertTrue(parser.append("ices\":[{\"delta\":{\"content\":\"Hi\"}}]}").isEmpty)

        let events = parser.append("\n\n")
        XCTAssertEqual(events, [.data("{\"choices\":[{\"delta\":{\"content\":\"Hi\"}}]}")])
        XCTAssertEqual(ChatStreamDecoder.deltaText(from: "{\"choices\":[{\"delta\":{\"content\":\"Hi\"}}]}"), "Hi")
    }

    func testAcceptsDataPrefixWithoutSpaceAndCRLF() {
        var parser = SSEParser()
        let events = parser.append("data:{\"ok\":true}\r\ndata: [DONE]\r\n")
        XCTAssertEqual(events, [.data("{\"ok\":true}"), .done])
    }

    func testIgnoresCommentsAndNonDataFields() {
        var parser = SSEParser()
        let events = parser.append(": keep-alive\nevent: message\ndata: {\"choices\":[{\"delta\":{\"content\":\"A\"}}]}\n")
        XCTAssertEqual(events, [.data("{\"choices\":[{\"delta\":{\"content\":\"A\"}}]}")])
    }

    func testFinishFlushesRemainderWithoutNewline() {
        var parser = SSEParser()
        XCTAssertTrue(parser.append("data: [DONE]").isEmpty)
        XCTAssertEqual(parser.finish(), [.done])
    }

    func testByteChunksAreDecodedAsUTF8() {
        var parser = SSEParser()
        let payload = "data: {\"choices\":[{\"delta\":{\"content\":\"adiós\"}}]}\n"
        let bytes = Array(payload.utf8)
        let split = bytes.count / 2
        XCTAssertTrue(parser.append(Data(bytes[..<split])).isEmpty)
        let events = parser.append(Data(bytes[split...]))
        XCTAssertEqual(events.count, 1)
        if case .data(let json) = events[0] {
            XCTAssertEqual(ChatStreamDecoder.deltaText(from: json), "adiós")
        } else {
            XCTFail("Se esperaba un evento data")
        }
    }
}
