import AppIntents
import Foundation

struct AskChatIntent: AppIntent {
    static var title: LocalizedStringResource = "Preguntar a NaN Chat"
    static var description = IntentDescription("Abre NaN Chat e inicia una nueva conversación, opcionalmente con una pregunta lista para enviar.")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Pregunta", description: "Texto opcional para enviar al chat.")
    var prompt: String?

    @MainActor
    func perform() async throws -> some IntentResult {
        let trimmed = prompt?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasPrompt = !(trimmed?.isEmpty ?? true)
        AppActionRouter.shared.trigger(.newChat(prompt: trimmed, autoSend: hasPrompt))
        return .result()
    }
}

struct StartVoiceChatIntent: AppIntent {
    static var title: LocalizedStringResource = "Nuevo chat por voz"
    static var description = IntentDescription("Abre NaN Chat e inicia el dictado por voz en español inmediatamente. Ideal para el Botón Acción del iPhone.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppActionRouter.shared.trigger(.startVoiceChat)
        return .result()
    }
}

struct NewTemporaryChatIntent: AppIntent {
    static var title: LocalizedStringResource = "Nuevo chat temporal"
    static var description = IntentDescription("Abre un chat temporal (incógnito) en NaN Chat que no se guarda en el historial.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppActionRouter.shared.trigger(.openTemporaryChat)
        return .result()
    }
}

struct ChatAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartVoiceChatIntent(),
            phrases: [
                "Chat por voz en \(.applicationName)",
                "Dictar en \(.applicationName)",
                "Hablar con \(.applicationName)"
            ],
            shortTitle: "Chat por voz",
            systemImageName: "mic.fill"
        )
        AppShortcut(
            intent: AskChatIntent(),
            phrases: [
                "Preguntar a \(.applicationName)",
                "Nuevo chat en \(.applicationName)"
            ],
            shortTitle: "Preguntar",
            systemImageName: "bubble.left.and.bubble.right.fill"
        )
        AppShortcut(
            intent: NewTemporaryChatIntent(),
            phrases: [
                "Chat temporal en \(.applicationName)",
                "Modo incógnito en \(.applicationName)"
            ],
            shortTitle: "Chat temporal",
            systemImageName: "eye.slash.fill"
        )
    }
}
