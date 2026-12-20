import Foundation

struct ExtractedDocument: Equatable, Sendable, Identifiable {
    var id: UUID
    var filename: String
    var fileExtension: String
    var pageCount: Int?
    var characterCount: Int
    var extractedText: String
    var wasTruncated: Bool

    init(
        id: UUID = UUID(),
        filename: String,
        fileExtension: String,
        pageCount: Int? = nil,
        characterCount: Int,
        extractedText: String,
        wasTruncated: Bool
    ) {
        self.id = id
        self.filename = filename
        self.fileExtension = fileExtension
        self.pageCount = pageCount
        self.characterCount = characterCount
        self.extractedText = extractedText
        self.wasTruncated = wasTruncated
    }
}

enum DocumentTextProcessor {
    static let characterCap = 60_000
    static let truncationNote = "\n\n[Documento truncado: se alcanzó el límite de 60.000 caracteres.]"

    static func clamp(_ text: String, cap: Int = characterCap) -> (text: String, truncated: Bool, originalCount: Int) {
        let original = text.count
        guard original > cap else {
            return (text, false, original)
        }
        let end = text.index(text.startIndex, offsetBy: cap)
        return (String(text[..<end]) + truncationNote, true, original)
    }

    static func wrapForPrompt(filename: String, text: String) -> String {
        """
        [Documento: \(filename)]
        \(text)
        [/Documento]
        """
    }

    static func decodeText(from data: Data) -> String? {
        if let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
        if let latin1 = String(data: data, encoding: .isoLatin1) {
            return latin1
        }
        return nil
    }

    static func makeExtracted(
        filename: String,
        rawText: String,
        pageCount: Int? = nil
    ) -> ExtractedDocument {
        let clamped = clamp(rawText)
        let ext = (filename as NSString).pathExtension.lowercased()
        return ExtractedDocument(
            filename: filename,
            fileExtension: ext,
            pageCount: pageCount,
            characterCount: clamped.originalCount,
            extractedText: clamped.text,
            wasTruncated: clamped.truncated
        )
    }
}
