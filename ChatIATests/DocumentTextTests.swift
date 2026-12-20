import XCTest
@testable import ChatIA

final class DocumentTextTests: XCTestCase {
    func testExtractsUTF8TextAndKeepsMetadata() {
        let extracted = DocumentTextProcessor.makeExtracted(
            filename: "notas.md",
            rawText: "# Título\nHola"
        )
        XCTAssertEqual(extracted.filename, "notas.md")
        XCTAssertEqual(extracted.fileExtension, "md")
        XCTAssertEqual(extracted.extractedText, "# Título\nHola")
        XCTAssertFalse(extracted.wasTruncated)
        XCTAssertEqual(extracted.characterCount, "# Título\nHola".count)
    }

    func testTruncatesLongDocumentsWithSpanishNote() {
        let raw = String(repeating: "a", count: DocumentTextProcessor.characterCap + 25)
        let extracted = DocumentTextProcessor.makeExtracted(filename: "largo.txt", rawText: raw)
        XCTAssertTrue(extracted.wasTruncated)
        XCTAssertEqual(extracted.characterCount, DocumentTextProcessor.characterCap + 25)
        XCTAssertTrue(extracted.extractedText.contains("Documento truncado"))
        XCTAssertTrue(extracted.extractedText.contains("60.000"))
        XCTAssertEqual(
            extracted.extractedText.replacingOccurrences(of: DocumentTextProcessor.truncationNote, with: "").count,
            DocumentTextProcessor.characterCap
        )
    }

    func testPromptWrapIncludesFilenameHeader() {
        let wrapped = DocumentTextProcessor.wrapForPrompt(filename: "datos.csv", text: "a,b")
        XCTAssertTrue(wrapped.contains("[Documento: datos.csv]"))
        XCTAssertTrue(wrapped.contains("[/Documento]"))
        XCTAssertTrue(wrapped.contains("a,b"))
    }

    func testOpenAIPayloadIncludesDocumentBlocks() throws {
        let block = DocumentTextProcessor.wrapForPrompt(filename: "codigo.swift", text: "print(1)")
        let data = try ChatPayloadBuilder.encodeRequest(
            model: "gpt-6.2-sol",
            systemPrompt: nil,
            temperature: 0.2,
            stream: true,
            turns: [ChatTurn(role: .user, text: "Revisa esto", documentBlocks: [block])]
        )
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        let content = try XCTUnwrap(messages[0]["content"] as? String)
        XCTAssertTrue(content.contains("Revisa esto"))
        XCTAssertTrue(content.contains("[Documento: codigo.swift]"))
    }
}
