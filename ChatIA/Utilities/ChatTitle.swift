import Foundation

enum ChatTitle {
    static let fallback = "Nueva conversación"
    static let maxLength = 42

    static func make(from text: String, hasImages: Bool, hasDocuments: Bool = false) -> String {
        let collapsed = text
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if collapsed.isEmpty {
            if hasDocuments { return "Documento adjunto" }
            return hasImages ? "Imagen adjunta" : fallback
        }

        if collapsed.count <= maxLength {
            return collapsed
        }

        let end = collapsed.index(collapsed.startIndex, offsetBy: maxLength)
        var slice = String(collapsed[..<end])
        if let lastSpace = slice.lastIndex(of: " "), lastSpace > slice.startIndex {
            slice = String(slice[..<lastSpace])
        }
        return slice.trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}
