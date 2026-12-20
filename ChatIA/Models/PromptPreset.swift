import Foundation

struct PromptPreset: Codable, Equatable, Identifiable, Sendable {
    var id: UUID
    var name: String
    var prompt: String
    var isBuiltIn: Bool
    var icon: String?
    var subtitle: String?

    init(
        id: UUID = UUID(),
        name: String,
        prompt: String,
        isBuiltIn: Bool,
        icon: String? = nil,
        subtitle: String? = nil
    ) {
        self.id = id
        self.name = name
        self.prompt = prompt
        self.isBuiltIn = isBuiltIn
        self.icon = icon
        self.subtitle = subtitle
    }

    var resolvedIcon: String {
        let trimmed = icon?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "text.bubble" : trimmed
    }
}

enum BuiltInPromptPresets {
    static let all: [PromptPreset] = [
        PromptPreset(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            name: "Asistente general",
            prompt: "Eres un asistente útil, claro y conciso. Responde en el idioma del usuario.",
            isBuiltIn: true,
            icon: "sparkles",
            subtitle: "Uso diario claro y equilibrado"
        ),
        PromptPreset(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            name: "Programador",
            prompt: "Eres un programador senior. Explica con precisión, propone código limpio y señala riesgos o casos límite.",
            isBuiltIn: true,
            icon: "chevron.left.forwardslash.chevron.right",
            subtitle: "Código limpio y casos límite"
        ),
        PromptPreset(
            id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
            name: "Revisor directo",
            prompt: "Revisa el texto o el código con franqueza. Señala errores, ambigüedades y mejoras concretas sin rodeos.",
            isBuiltIn: true,
            icon: "checkmark.seal",
            subtitle: "Crítica directa sin rodeos"
        ),
        PromptPreset(
            id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
            name: "Resumen de documentos",
            prompt: "Resume los documentos adjuntos con fidelidad. Distingue hechos, cifras y conclusiones, y cita el nombre del archivo cuando ayude.",
            isBuiltIn: true,
            icon: "doc.text.magnifyingglass",
            subtitle: "Hechos, cifras y conclusiones"
        ),
        PromptPreset(
            id: UUID(uuidString: "55555555-5555-5555-5555-555555555555")!,
            name: "Traductor",
            prompt: "Traduce el texto al idioma que pida el usuario. Conserva el tono, el formato y los nombres propios.",
            isBuiltIn: true,
            icon: "character.book.closed",
            subtitle: "Fiel al tono y formato"
        )
    ]
}

struct WritingStyleConfig: Codable, Equatable, Sendable {
    enum Personality: String, Codable, CaseIterable, Identifiable, Sendable {
        case `default` = "default"
        case directTechnical = "directTechnical"
        case warmNatural = "warmNatural"
        case analyticalCritical = "analyticalCritical"
        case creative = "creative"
        case custom = "custom"

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .default: return "Por defecto"
            case .directTechnical: return "Directo y técnico"
            case .warmNatural: return "Cercano y natural"
            case .analyticalCritical: return "Analítico y crítico"
            case .creative: return "Creativo"
            case .custom: return "Personalizada"
            }
        }

        var instruction: String? {
            switch self {
            case .default:
                return nil
            case .directTechnical:
                return "Adopta un tono directo, preciso y técnico. Prioriza exactitud, datos y soluciones prácticas."
            case .warmNatural:
                return "Adopta un tono cercano, natural y conversacional, como un compañero inteligente y claro."
            case .analyticalCritical:
                return "Adopta un tono analítico y crítico. Cuestiona supuestos débiles, sopesa pros y contras y señala riesgos reales."
            case .creative:
                return "Adopta un tono creativo, expresivo y original, buscando ángulos frescos y buenas metáforas cuando encajen."
            case .custom:
                return nil
            }
        }
    }

    var personality: Personality = .default
    var customPersonality: String = ""
    var forbidEmDash: Bool = false
    var noFiller: Bool = false
    var conciseMode: Bool = false
    var spainSpanish: Bool = false
    var avoidUnnecessaryLists: Bool = false
    var customWritingRules: String = ""

    var hasActiveRules: Bool {
        promptBlock() != nil
    }

    func promptBlock() -> String? {
        var lines: [String] = []

        if personality == .custom {
            let trimmed = customPersonality.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                lines.append("- Personalidad: \(trimmed)")
            }
        } else if let instr = personality.instruction {
            lines.append("- Personalidad: \(instr)")
        }

        if forbidEmDash {
            lines.append("- NUNCA uses rayas largas (—) ni semirrayas (–). Sustitúyelas siempre por comas, paréntesis o puntos.")
        }
        if noFiller {
            lines.append("- Sin saludos, disculpas ni frases de relleno típicas de IA (nada de «¡Claro!», «Buena pregunta», «Espero que te ayude»). Empieza directamente con la respuesta.")
        }
        if conciseMode {
            lines.append("- Sé conciso y ve al grano. Elimina paja y repeticiones innecesarias.")
        }
        if spainSpanish {
            lines.append("- Escribe en español de España natural (tuteo, léxico y expresiones naturales de España cuando corresponda).")
        }
        if avoidUnnecessaryLists {
            lines.append("- Prefiere prosa natural y párrafos bien hilados; evita listas con viñetas salvo cuando el usuario pida una lista o sea realmente necesario.")
        }

        let extra = customWritingRules.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty {
            lines.append("- Reglas adicionales del usuario: \(extra)")
        }

        guard !lines.isEmpty else { return nil }
        return "[Personalidad y estilo de escritura]\n" + lines.joined(separator: "\n")
    }
}
