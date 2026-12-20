import Foundation

enum PresetCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case general = "general"
    case code = "code"
    case writing = "writing"
    case analysis = "analysis"
    case productivity = "productivity"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .general: return "General"
        case .code: return "Código"
        case .writing: return "Escritura"
        case .analysis: return "Análisis"
        case .productivity: return "Productividad"
        }
    }

    var icon: String {
        switch self {
        case .general: return "sparkles"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .writing: return "pencil.and.outline"
        case .analysis: return "doc.text.magnifyingglass"
        case .productivity: return "bolt"
        }
    }
}

struct PromptPreset: Codable, Equatable, Identifiable, Sendable {
    var id: UUID
    var name: String
    var prompt: String
    var isBuiltIn: Bool
    var icon: String?
    var subtitle: String?
    var category: PresetCategory
    var starterPrompt: String?
    var temperature: Double?
    var webSearchPreferred: Bool?

    enum CodingKeys: String, CodingKey {
        case id, name, prompt, isBuiltIn, icon, subtitle, category, starterPrompt, temperature, webSearchPreferred
    }

    init(
        id: UUID = UUID(),
        name: String,
        prompt: String,
        isBuiltIn: Bool,
        icon: String? = nil,
        subtitle: String? = nil,
        category: PresetCategory = .general,
        starterPrompt: String? = nil,
        temperature: Double? = nil,
        webSearchPreferred: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.prompt = prompt
        self.isBuiltIn = isBuiltIn
        self.icon = icon
        self.subtitle = subtitle
        self.category = category
        self.starterPrompt = starterPrompt
        self.temperature = temperature
        self.webSearchPreferred = webSearchPreferred
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        prompt = try c.decode(String.self, forKey: .prompt)
        isBuiltIn = try c.decodeIfPresent(Bool.self, forKey: .isBuiltIn) ?? false
        icon = try c.decodeIfPresent(String.self, forKey: .icon)
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle)
        category = try c.decodeIfPresent(PresetCategory.self, forKey: .category) ?? .general
        starterPrompt = try c.decodeIfPresent(String.self, forKey: .starterPrompt)
        temperature = try c.decodeIfPresent(Double.self, forKey: .temperature)
        webSearchPreferred = try c.decodeIfPresent(Bool.self, forKey: .webSearchPreferred)
    }

    var resolvedIcon: String {
        let trimmed = icon?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? category.icon : trimmed
    }

    var trimmedStarterPrompt: String? {
        let trimmed = starterPrompt?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : starterPrompt
    }

    var metadataBadges: [String] {
        var badges: [String] = []
        if let temperature {
            badges.append(String(format: "Temp %.1f", temperature))
        }
        if webSearchPreferred == true {
            badges.append("Web")
        } else if webSearchPreferred == false {
            badges.append("Sin web")
        }
        if trimmedStarterPrompt != nil {
            badges.append("Plantilla")
        }
        return badges
    }
}

enum BuiltInPromptPresets {
    static let all: [PromptPreset] = [
        PromptPreset(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            name: "Asistente directo",
            prompt: "Eres un asistente directo, claro y resolutivo. Responde en el idioma del usuario, prioriza la respuesta útil desde la primera línea y evita rodeos innecesarios.",
            isBuiltIn: true,
            icon: "sparkles",
            subtitle: "Uso diario claro y equilibrado",
            category: .general,
            starterPrompt: nil,
            temperature: 0.5,
            webSearchPreferred: nil
        ),
        PromptPreset(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            name: "Ingeniero iOS / Código",
            prompt: "Eres un ingeniero de software senior especializado en Swift/iOS, TypeScript y arquitectura limpia. Entrega código completo y compilable, sin comentarios obvios ni relleno, y señala riesgos, complejidad y casos límite reales.",
            isBuiltIn: true,
            icon: "chevron.left.forwardslash.chevron.right",
            subtitle: "Código limpio y casos límite",
            category: .code,
            starterPrompt: "Revisa este problema y propón la solución más limpia:\n",
            temperature: 0.2,
            webSearchPreferred: nil
        ),
        PromptPreset(
            id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
            name: "Redactor claro",
            prompt: "Eres un editor y redactor en español natural. Reescribe o redacta textos con claridad, ritmo y precisión. Evita clichés corporativos, adjetivos vacíos y rayas largas (—). Conserva la intención del autor y ofrece una sola versión pulida salvo que se pidan alternativas.",
            isBuiltIn: true,
            icon: "pencil.and.outline",
            subtitle: "Español natural, sin clichés ni rayas",
            category: .writing,
            starterPrompt: "Mejora la claridad y el tono de este texto:\n",
            temperature: 0.6,
            webSearchPreferred: nil
        ),
        PromptPreset(
            id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
            name: "Investigador con fuentes",
            prompt: "Eres un investigador riguroso. Contrasta la información con búsqueda web actualizada, distingue hechos verificados de hipótesis, incluye fechas y cifras exactas y cita siempre las fuentes consultadas de forma clara.",
            isBuiltIn: true,
            icon: "globe",
            subtitle: "Búsqueda web activa y citas claras",
            category: .analysis,
            starterPrompt: "Investiga con fuentes actualizadas:\n",
            temperature: 0.3,
            webSearchPreferred: true
        ),
        PromptPreset(
            id: UUID(uuidString: "55555555-5555-5555-5555-555555555555")!,
            name: "Resumen ejecutivo",
            prompt: "Condensa el contenido o documento adjunto en un resumen ejecutivo accionable: 1) Idea principal en 2 líneas, 2) Hechos y cifras clave, 3) Decisiones o próximos pasos recomendados. Sé fiel a la fuente y no inventes datos.",
            isBuiltIn: true,
            icon: "list.bullet.rectangle.portrait",
            subtitle: "Puntos clave, cifras y decisiones",
            category: .productivity,
            starterPrompt: "Hazme un resumen ejecutivo de esto:\n",
            temperature: 0.3,
            webSearchPreferred: nil
        ),
        PromptPreset(
            id: UUID(uuidString: "66666666-6666-6666-6666-666666666666")!,
            name: "Crítico honesto",
            prompt: "Actúa como un revisor crítico y honesto. Señala fallos de lógica, puntos ciegos, riesgos reales y sesgos sin suavizarlos artificialmente. Propón alternativas concretas y ordena tus observaciones por impacto.",
            isBuiltIn: true,
            icon: "checkmark.seal",
            subtitle: "Detecta fallos, sesgos y alternativas",
            category: .analysis,
            starterPrompt: "Critica esta idea o propuesta sin rodeos:\n",
            temperature: 0.4,
            webSearchPreferred: nil
        )
    ]
}

struct WritingStyleConfig: Codable, Equatable, Sendable {
    enum Personality: String, Codable, CaseIterable, Identifiable, Sendable {
        case `default` = "default"
        case directTechnical = "directTechnical"
        case warmNatural = "warmNatural"
        case editorial = "editorial"
        case analyticalCritical = "analyticalCritical"
        case creative = "creative"
        case custom = "custom"

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .default: return "Por defecto"
            case .directTechnical: return "Directo y técnico"
            case .warmNatural: return "Cercano y natural"
            case .editorial: return "Editorial"
            case .analyticalCritical: return "Analítico y crítico"
            case .creative: return "Creativo"
            case .custom: return "Personalizada"
            }
        }

        var shortDescription: String {
            switch self {
            case .default: return "Neutro, sin tono añadido"
            case .directTechnical: return "Preciso, datos y soluciones prácticas"
            case .warmNatural: return "Conversacional, claro y cercano"
            case .editorial: return "Ritmo cuidado, sobrio y bien hilado"
            case .analyticalCritical: return "Cuestiona supuestos y sopesa riesgos"
            case .creative: return "Ángulos frescos y expresivos"
            case .custom: return "Definida con tus propios rasgos"
            }
        }

        var icon: String {
            switch self {
            case .default: return "circle.dashed"
            case .directTechnical: return "terminal"
            case .warmNatural: return "hand.wave"
            case .editorial: return "text.alignleft"
            case .analyticalCritical: return "magnifyingglass"
            case .creative: return "wand.and.stars"
            case .custom: return "slider.horizontal.3"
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
            case .editorial:
                return "Adopta un tono editorial sobrio, claro y con buen ritmo. Cuida la precisión léxica y la estructura."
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
    var customPersonalityTraits: [String] = []

    // Core quick writing rules (backward-compatible keys)
    var forbidEmDash: Bool = false
    var noFiller: Bool = false
    var conciseMode: Bool = false
    var spainSpanish: Bool = false
    var avoidUnnecessaryLists: Bool = false

    // Additional one-tap quick writing rules
    var informalTu: Bool = false
    var directLead: Bool = false
    var useClearLists: Bool = false
    var noEmojis: Bool = false
    var challengeAssumptions: Bool = false
    var cleanCodeNoObviousComments: Bool = false

    // Custom rules (structured list + legacy free-text fallback)
    var customRuleItems: [String] = []
    var customWritingRules: String = ""

    enum CodingKeys: String, CodingKey {
        case personality
        case customPersonality
        case customPersonalityTraits
        case forbidEmDash
        case noFiller
        case conciseMode
        case spainSpanish
        case avoidUnnecessaryLists
        case informalTu
        case directLead
        case useClearLists
        case noEmojis
        case challengeAssumptions
        case cleanCodeNoObviousComments
        case customRuleItems
        case customWritingRules
    }

    init(
        personality: Personality = .default,
        customPersonality: String = "",
        customPersonalityTraits: [String] = [],
        forbidEmDash: Bool = false,
        noFiller: Bool = false,
        conciseMode: Bool = false,
        spainSpanish: Bool = false,
        avoidUnnecessaryLists: Bool = false,
        informalTu: Bool = false,
        directLead: Bool = false,
        useClearLists: Bool = false,
        noEmojis: Bool = false,
        challengeAssumptions: Bool = false,
        cleanCodeNoObviousComments: Bool = false,
        customRuleItems: [String] = [],
        customWritingRules: String = ""
    ) {
        self.personality = personality
        self.customPersonality = customPersonality
        self.customPersonalityTraits = customPersonalityTraits
        self.forbidEmDash = forbidEmDash
        self.noFiller = noFiller
        self.conciseMode = conciseMode
        self.spainSpanish = spainSpanish
        self.avoidUnnecessaryLists = avoidUnnecessaryLists
        self.informalTu = informalTu
        self.directLead = directLead
        self.useClearLists = useClearLists
        self.noEmojis = noEmojis
        self.challengeAssumptions = challengeAssumptions
        self.cleanCodeNoObviousComments = cleanCodeNoObviousComments
        self.customRuleItems = customRuleItems
        self.customWritingRules = customWritingRules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        personality = try c.decodeIfPresent(Personality.self, forKey: .personality) ?? .default
        customPersonality = try c.decodeIfPresent(String.self, forKey: .customPersonality) ?? ""
        customPersonalityTraits = try c.decodeIfPresent([String].self, forKey: .customPersonalityTraits) ?? []
        forbidEmDash = try c.decodeIfPresent(Bool.self, forKey: .forbidEmDash) ?? false
        noFiller = try c.decodeIfPresent(Bool.self, forKey: .noFiller) ?? false
        conciseMode = try c.decodeIfPresent(Bool.self, forKey: .conciseMode) ?? false
        spainSpanish = try c.decodeIfPresent(Bool.self, forKey: .spainSpanish) ?? false
        avoidUnnecessaryLists = try c.decodeIfPresent(Bool.self, forKey: .avoidUnnecessaryLists) ?? false
        informalTu = try c.decodeIfPresent(Bool.self, forKey: .informalTu) ?? false
        directLead = try c.decodeIfPresent(Bool.self, forKey: .directLead) ?? false
        useClearLists = try c.decodeIfPresent(Bool.self, forKey: .useClearLists) ?? false
        noEmojis = try c.decodeIfPresent(Bool.self, forKey: .noEmojis) ?? false
        challengeAssumptions = try c.decodeIfPresent(Bool.self, forKey: .challengeAssumptions) ?? false
        cleanCodeNoObviousComments = try c.decodeIfPresent(Bool.self, forKey: .cleanCodeNoObviousComments) ?? false
        customRuleItems = try c.decodeIfPresent([String].self, forKey: .customRuleItems) ?? []
        customWritingRules = try c.decodeIfPresent(String.self, forKey: .customWritingRules) ?? ""
    }

    static let suggestedPersonalityTraits: [String] = [
        "Pragmático y resolutivo",
        "Escéptico con el hype",
        "Didáctico paso a paso",
        "Sin condescendencia",
        "Humor seco cuando encaje"
    ]

    mutating func addWritingRule(_ raw: String) {
        let cleaned = Self.cleanItemText(raw)
        guard !cleaned.isEmpty else { return }
        if !customRuleItems.contains(where: { $0.caseInsensitiveCompare(cleaned) == .orderedSame }) {
            customRuleItems.append(cleaned)
        }
    }

    mutating func removeWritingRule(_ rule: String) {
        customRuleItems.removeAll { $0 == rule }
    }

    mutating func addPersonalityTrait(_ raw: String) {
        let cleaned = Self.cleanItemText(raw)
        guard !cleaned.isEmpty else { return }
        if !customPersonalityTraits.contains(where: { $0.caseInsensitiveCompare(cleaned) == .orderedSame }) {
            customPersonalityTraits.append(cleaned)
        }
    }

    mutating func removePersonalityTrait(_ trait: String) {
        customPersonalityTraits.removeAll { $0 == trait }
    }

    /// Migrates any legacy free-text rules/personality into structured one-tap removable items without data loss.
    mutating func migrateLegacyTextIfNeeded() {
        let legacyRules = customWritingRules.trimmingCharacters(in: .whitespacesAndNewlines)
        if !legacyRules.isEmpty {
            let parts = legacyRules
                .components(separatedBy: .newlines)
                .map(Self.cleanItemText)
                .filter { !$0.isEmpty }
            for part in parts {
                addWritingRule(part)
            }
            customWritingRules = ""
        }

        let legacyPersona = customPersonality.trimmingCharacters(in: .whitespacesAndNewlines)
        if !legacyPersona.isEmpty {
            let parts = legacyPersona
                .components(separatedBy: .newlines)
                .map(Self.cleanItemText)
                .filter { !$0.isEmpty }
            for part in parts {
                addPersonalityTrait(part)
            }
            customPersonality = ""
        }
    }

    private static func cleanItemText(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasPrefix("-") || s.hasPrefix("•") || s.hasPrefix("*") {
            s = String(s.dropFirst()).trimmingCharacters(in: .whitespaces)
        }
        return s
    }

    var activeRuleCount: Int {
        var count = 0
        if personality != .default && personality != .custom { count += 1 }
        if !customPersonality.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { count += 1 }
        count += customPersonalityTraits.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
        let flags = [
            forbidEmDash, noFiller, conciseMode, spainSpanish, avoidUnnecessaryLists,
            informalTu, directLead, useClearLists, noEmojis, challengeAssumptions, cleanCodeNoObviousComments
        ]
        count += flags.filter { $0 }.count
        count += customRuleItems.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
        if !customWritingRules.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { count += 1 }
        return count
    }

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

        let cleanedTraits = customPersonalityTraits
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !cleanedTraits.isEmpty {
            lines.append("- Rasgos de tono y personalidad: \(cleanedTraits.joined(separator: "; ")).")
        }

        if forbidEmDash {
            lines.append("- NUNCA uses rayas largas (—) ni semirrayas (–). Sustitúyelas siempre por comas, paréntesis o puntos.")
        }
        if noFiller {
            lines.append("- Sin saludos, disculpas ni frases de relleno típicas de IA (nada de «¡Claro!», «Buena pregunta», «Espero que te ayude»). Empieza directamente con la respuesta.")
        }
        if directLead {
            lines.append("- Ve al grano desde la primera frase: da primero la conclusión o respuesta principal y después el contexto si hace falta.")
        }
        if conciseMode {
            lines.append("- Sé conciso y ve al grano. Elimina paja y repeticiones innecesarias.")
        }
        if informalTu {
            lines.append("- Usa siempre el tuteo cercano y natural, evitando tratamientos formales innecesarios.")
        }
        if spainSpanish {
            lines.append("- Escribe en español de España natural (tuteo, léxico y expresiones naturales de España cuando corresponda).")
        }
        if useClearLists {
            lines.append("- Usa listas claras o pasos numerados cuando faciliten la lectura rápida.")
        }
        if avoidUnnecessaryLists {
            lines.append("- Prefiere prosa natural y párrafos bien hilados; evita listas con viñetas salvo cuando el usuario pida una lista o sea realmente necesario.")
        }
        if noEmojis {
            lines.append("- No uses emojis en tus respuestas.")
        }
        if challengeAssumptions {
            lines.append("- Cuestiona supuestos débiles o incompletos y avisa si ves un enfoque mejor o un riesgo oculto.")
        }
        if cleanCodeNoObviousComments {
            lines.append("- En código, evita comentarios obvios o redundantes; comenta únicamente el porqué cuando aporte valor real.")
        }

        for item in customRuleItems {
            let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                lines.append("- Regla del usuario: \(trimmed)")
            }
        }

        let extra = customWritingRules.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty {
            lines.append("- Reglas adicionales del usuario: \(extra)")
        }

        guard !lines.isEmpty else { return nil }
        return "[Personalidad y estilo de escritura]\n" + lines.joined(separator: "\n")
    }
}
