import Foundation
import PDFKit
import UniformTypeIdentifiers

enum DocumentAttachmentError: LocalizedError {
    case unreadable
    case empty

    var errorDescription: String? {
        switch self {
        case .unreadable:
            return "No se pudo leer el documento. Prueba con otro archivo de texto o PDF."
        case .empty:
            return "El documento no contiene texto legible."
        }
    }
}

enum DocumentAttachmentService {
    static let supportedTypes: [UTType] = [
        .pdf,
        .plainText,
        .utf8PlainText,
        .sourceCode,
        .json,
        .commaSeparatedText,
        .xml,
        UTType(filenameExtension: "yaml") ?? .data,
        UTType(filenameExtension: "yml") ?? .data,
        .html,
        .data,
        UTType(filenameExtension: "md") ?? .plainText,
        UTType(filenameExtension: "markdown") ?? .plainText,
        UTType(filenameExtension: "swift") ?? .sourceCode,
        UTType(filenameExtension: "py") ?? .sourceCode,
        UTType(filenameExtension: "ts") ?? .sourceCode,
        UTType(filenameExtension: "js") ?? .sourceCode
    ]

    static func extract(from url: URL) throws -> ExtractedDocument {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }

        let filename = url.lastPathComponent
        let ext = url.pathExtension.lowercased()

        if ext == "pdf" {
            return try extractPDF(from: url, filename: filename)
        }

        let data = try Data(contentsOf: url)
        guard let text = DocumentTextProcessor.decodeText(from: data) else {
            throw DocumentAttachmentError.unreadable
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw DocumentAttachmentError.empty }
        return DocumentTextProcessor.makeExtracted(filename: filename, rawText: text)
    }

    private static func extractPDF(from url: URL, filename: String) throws -> ExtractedDocument {
        guard let document = PDFDocument(url: url) else {
            throw DocumentAttachmentError.unreadable
        }
        var pages: [String] = []
        for index in 0..<document.pageCount {
            let pageText = document.page(at: index)?.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !pageText.isEmpty {
                pages.append("Página \(index + 1)\n\(pageText)")
            }
        }
        let joined = pages.joined(separator: "\n\n")
        guard !joined.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw DocumentAttachmentError.empty
        }
        return DocumentTextProcessor.makeExtracted(
            filename: filename,
            rawText: joined,
            pageCount: document.pageCount
        )
    }
}
