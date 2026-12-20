import SwiftData
import SwiftUI

@main
struct ChatIAApp: App {
    @State private var settings = SettingsStore()

    private let container: ModelContainer = {
        let schema = Schema([
            Conversation.self,
            ChatMessage.self,
            ImageAttachment.self,
            DocumentAttachment.self,
            ProjectFolder.self,
            MemoryItem.self,
            TokenUsageRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("No se pudo iniciar el almacenamiento local: \(error.localizedDescription)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(\.appAppearanceMode, settings.appearanceMode)
                .environment(\.chatFontScale, settings.chatFontScale)
                .preferredColorScheme(settings.appearanceMode.preferredColorScheme)
                .tint(AppTheme.accent)
                .onOpenURL { url in
                    AppActionRouter.shared.handleURL(url)
                }
        }
        .modelContainer(container)
    }
}
