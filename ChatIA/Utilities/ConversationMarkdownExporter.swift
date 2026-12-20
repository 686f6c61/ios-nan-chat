import Foundation

enum ConversationMarkdownExporter {
    static func export(
        title: String,
        providerName: String,
        model: String,
        date: Date,
        messages: [ExportMessage]
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es_ES")
        formatter.dateStyle = .long
        formatter.timeStyle = .short

        var lines: [String] = [
            "# \(title)",
            "",
            "- Proveedor: \(providerName)",
            "- Modelo: \(model)",
            "- Fecha: \(formatter.string(from: date))",
            ""
        ]

        for message in messages {
            let heading = message.role == .user ? "Usuario" : "Asistente"
            lines.append("## \(heading)")
            lines.append("")
            if !message.documentNames.isEmpty {
                lines.append("Documentos: \(message.documentNames.joined(separator: ", "))")
                lines.append("")
            }
            if !message.imageCount.isZero {
                lines.append("Imágenes adjuntas: \(message.imageCount)")
                lines.append("")
            }
            if let reasoning = message.reasoning, !reasoning.isEmpty {
                lines.append("<details>")
                lines.append("<summary>Razonamiento</summary>")
                lines.append("")
                lines.append(reasoning)
                lines.append("")
                lines.append("</details>")
                lines.append("")
            }
            let body = message.content.trimmingCharacters(in: .whitespacesAndNewlines)
            lines.append(body.isEmpty ? "_(sin texto)_" : body)
            lines.append("")
        }

        return lines.joined(separator: "\n")
    }
}

struct ExportMessage: Equatable {
    var role: MessageRole
    var content: String
    var reasoning: String?
    var documentNames: [String]
    var imageCount: Int
}

private extension Int {
    var isZero: Bool { self == 0 }
}
