import Foundation
import Observation
import UIKit

enum AppPendingAction: Equatable {
    case newChat(prompt: String?, autoSend: Bool)
    case startVoiceChat
    case openTemporaryChat
    case openArena
    case sharedPayload(text: String?, url: String?, fromPasteboard: Bool)
}

struct SharedPasteboardPayload: Codable {
    var text: String?
    var url: String?
    var filename: String?
    var imageBase64: String?
}

@MainActor
@Observable
final class AppActionRouter {
    static let shared = AppActionRouter()

    var pendingAction: AppPendingAction?
    var pendingDraftByConversation: [UUID: String] = [:]
    var pendingImageByConversation: [UUID: Data] = [:]
    var pendingAutoSendConversations: Set<UUID> = []
    var pendingAutoVoiceConversations: Set<UUID> = []

    static let pasteboardPrefix = "CHAT686F6C61_SHARE_V1:"
    static let appGroupID = "group.dev.686f6c61.chat"
    static let handoffFilename = "shared-handoff.json"

    func trigger(_ action: AppPendingAction) {
        pendingAction = action
    }

    func consumeAction() -> AppPendingAction? {
        let action = pendingAction
        pendingAction = nil
        return action
    }

    func handleURL(_ url: URL) {
        guard let scheme = url.scheme?.lowercased(), scheme == "chat686f6c61" || scheme == "nanchat" else { return }
        let host = (url.host ?? "").lowercased()
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let queryItems = components?.queryItems ?? []
        let queryValue: (String) -> String? = { name in
            queryItems.first(where: { $0.name == name })?.value
        }

        switch host {
        case "voice":
            trigger(.startVoiceChat)
        case "temporary", "incognito":
            trigger(.openTemporaryChat)
        case "arena":
            trigger(.openArena)
        case "share":
            let text = queryValue("text")
            let sharedURL = queryValue("url")
            let fromPB = queryValue("pasteboard") == "1" || queryValue("group") == "1"
            trigger(.sharedPayload(text: text, url: sharedURL, fromPasteboard: fromPB))
        case "new":
            let prompt = queryValue("prompt")
            let autoSend = queryValue("autosend") == "1"
            trigger(.newChat(prompt: prompt, autoSend: autoSend))
        default:
            let prompt = queryValue("prompt")
            trigger(.newChat(prompt: prompt, autoSend: false))
        }
    }

    static func readPasteboardSharePayload() -> SharedPasteboardPayload? {
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            let fileURL = containerURL.appendingPathComponent(handoffFilename)
            if let data = try? Data(contentsOf: fileURL),
               let payload = try? JSONDecoder().decode(SharedPasteboardPayload.self, from: data) {
                try? FileManager.default.removeItem(at: fileURL)
                return payload
            }
        }
        if let defaults = UserDefaults(suiteName: appGroupID),
           let data = defaults.data(forKey: handoffFilename),
           let payload = try? JSONDecoder().decode(SharedPasteboardPayload.self, from: data) {
            defaults.removeObject(forKey: handoffFilename)
            return payload
        }
        if let raw = UIPasteboard.general.string, raw.hasPrefix(pasteboardPrefix) {
            let jsonStr = String(raw.dropFirst(pasteboardPrefix.count))
            if let data = jsonStr.data(using: .utf8),
               let payload = try? JSONDecoder().decode(SharedPasteboardPayload.self, from: data) {
                return payload
            }
        }
        if let image = UIPasteboard.general.image,
           let jpeg = ImageProcessor.jpegData(from: image) {
            return SharedPasteboardPayload(imageBase64: jpeg.base64EncodedString())
        }
        if let str = UIPasteboard.general.string, !str.isEmpty {
            return SharedPasteboardPayload(text: str)
        }
        return nil
    }
}
