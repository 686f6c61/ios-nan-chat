import XCTest
@testable import ChatIA

final class MarkdownExportTests: XCTestCase {
    func testExportIncludesTitleProviderModelAndDocuments() {
        let markdown = ConversationMarkdownExporter.export(
            title: "Informe semanal",
            providerName: "OpenAI",
            model: "gpt-6.2-sol",
            date: Date(timeIntervalSince1970: 1_700_000_000),
            messages: [
                ExportMessage(
                    role: .user,
                    content: "Resume el archivo",
                    reasoning: nil,
                    documentNames: ["informe.pdf"],
                    imageCount: 0
                ),
                ExportMessage(
                    role: .assistant,
                    content: "El informe habla de ventas.",
                    reasoning: "Leí el PDF",
                    documentNames: [],
                    imageCount: 0
                )
            ]
        )

        XCTAssertTrue(markdown.contains("# Informe semanal"))
        XCTAssertTrue(markdown.contains("Proveedor: OpenAI"))
        XCTAssertTrue(markdown.contains("Modelo: gpt-6.2-sol"))
        XCTAssertTrue(markdown.contains("Documentos: informe.pdf"))
        XCTAssertTrue(markdown.contains("## Usuario"))
        XCTAssertTrue(markdown.contains("## Asistente"))
        XCTAssertTrue(markdown.contains("Leí el PDF"))
        XCTAssertTrue(markdown.contains("El informe habla de ventas."))
    }

    func testSpeechStripperRemovesBasicMarkdown() {
        let stripped = MarkdownSpeechStripper.strip("**Hola** [mundo](https://example.com)\n```swift\nprint(1)\n```")
        XCTAssertTrue(stripped.contains("Hola"))
        XCTAssertTrue(stripped.contains("mundo"))
        XCTAssertFalse(stripped.contains("**"))
        XCTAssertFalse(stripped.contains("https://example.com"))
        XCTAssertFalse(stripped.contains("print(1)"))
    }
}
