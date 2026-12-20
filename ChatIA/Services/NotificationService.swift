import Foundation
import UIKit
import UserNotifications

enum NotificationService {
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus
    }

    @MainActor
    static func scheduleResponseReady(
        conversationTitle: String,
        previewText: String,
        onlyInBackground: Bool,
        soundEnabled: Bool
    ) {
        if onlyInBackground && UIApplication.shared.applicationState == .active {
            return
        }

        let cleaned = MarkdownSpeechStripper.cleanForSpeech(previewText)
        let body: String
        if cleaned.count > 120 {
            let idx = cleaned.index(cleaned.startIndex, offsetBy: 120)
            body = String(cleaned[..<idx]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
        } else if cleaned.isEmpty {
            body = "Tu respuesta ya está disponible en NaN Chat."
        } else {
            body = cleaned
        }

        let content = UNMutableNotificationContent()
        content.title = "Respuesta lista"
        let trimmedTitle = conversationTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTitle.isEmpty {
            content.subtitle = trimmedTitle
        }
        content.body = body
        if soundEnabled {
            content.sound = .default
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.2, repeats: false)
        let request = UNNotificationRequest(
            identifier: "chatia.response.\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }
}
