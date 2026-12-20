import PDFKit
import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    private struct SharePayload: Codable {
        var text: String?
        var url: String?
        var filename: String?
        var imageBase64: String?
    }

    private let pasteboardPrefix = "CHAT686F6C61_SHARE_V1:"
    private let appGroupID = "group.dev.686f6c61.chat"
    private let handoffFilename = "shared-handoff.json"

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        handleSharedItems()
    }

    private func handleSharedItems() {
        guard let extensionItems = extensionContext?.inputItems as? [NSExtensionItem] else {
            finish()
            return
        }

        let providers = extensionItems.flatMap { $0.attachments ?? [] }
        guard !providers.isEmpty else {
            finish()
            return
        }

        Task { @MainActor in
            var sharedURL: String?
            var sharedText: String?
            var sharedFilename: String?
            var sharedImageB64: String?

            for provider in providers {
                if sharedURL == nil, provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                    if let url = await loadURL(from: provider) {
                        if url.isFileURL {
                            sharedFilename = url.lastPathComponent
                            if let extracted = extractTextFromFileURL(url) {
                                sharedText = extracted
                            }
                        } else {
                            sharedURL = url.absoluteString
                        }
                    }
                } else if sharedText == nil, provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    sharedText = await loadText(from: provider)
                } else if sharedText == nil, provider.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) {
                    if let url = await loadFileURL(from: provider, typeIdentifier: UTType.pdf.identifier) {
                        sharedFilename = url.lastPathComponent
                        sharedText = extractTextFromFileURL(url)
                    }
                } else if sharedImageB64 == nil, provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                    if let jpeg = await loadImageJPEG(from: provider) {
                        sharedImageB64 = jpeg.base64EncodedString()
                    }
                }
            }

            let targetURL = buildHandoffURL(
                text: sharedText,
                url: sharedURL,
                filename: sharedFilename,
                imageBase64: sharedImageB64
            )
            openHostApp(url: targetURL)
            finish()
        }
    }

    private func buildHandoffURL(text: String?, url: String?, filename: String?, imageBase64: String?) -> URL {
        let needsContainer = imageBase64 != nil || (text?.count ?? 0) > 1200 || filename != nil
        if needsContainer {
            let finalText: String?
            if let filename, let text {
                finalText = "Archivo compartido: \(filename)\n\n\(text)"
            } else {
                finalText = text
            }
            let payload = SharePayload(text: finalText, url: url, filename: filename, imageBase64: imageBase64)
            if let data = try? JSONEncoder().encode(payload) {
                if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
                    let target = containerURL.appendingPathComponent(handoffFilename)
                    if (try? data.write(to: target, options: .atomic)) != nil {
                        return URL(string: "nanchat://share?group=1")!
                    }
                }
                if let defaults = UserDefaults(suiteName: appGroupID) {
                    defaults.set(data, forKey: handoffFilename)
                    return URL(string: "nanchat://share?group=1")!
                }
                if let json = String(data: data, encoding: .utf8) {
                    UIPasteboard.general.string = pasteboardPrefix + json
                }
            }
            return URL(string: "nanchat://share?pasteboard=1")!
        }

        var components = URLComponents()
        components.scheme = "nanchat"
        components.host = "share"
        var items: [URLQueryItem] = []
        if let url, !url.isEmpty {
            items.append(URLQueryItem(name: "url", value: url))
        }
        if let text, !text.isEmpty {
            items.append(URLQueryItem(name: "text", value: text))
        }
        components.queryItems = items.isEmpty ? nil : items
        return components.url ?? URL(string: "nanchat://new")!
    }

    private func openHostApp(url: URL) {
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url, options: [:], completionHandler: nil)
                return
            }
            let selector = sel_registerName("openURL:")
            if current.responds(to: selector) {
                current.perform(selector, with: url)
                return
            }
            responder = current.next
        }
    }

    private func finish() {
        extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
    }

    private func loadURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { item, _ in
                if let url = item as? URL {
                    continuation.resume(returning: url)
                } else if let str = item as? String, let url = URL(string: str) {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func loadFileURL(from provider: NSItemProvider, typeIdentifier: String) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { item, _ in
                continuation.resume(returning: item as? URL)
            }
        }
    }

    private func loadText(from provider: NSItemProvider) async -> String? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
                continuation.resume(returning: item as? String)
            }
        }
    }

    private func loadImageJPEG(from provider: NSItemProvider) async -> Data? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.image.identifier, options: nil) { item, _ in
                if let image = item as? UIImage {
                    continuation.resume(returning: image.jpegData(compressionQuality: 0.78))
                } else if let url = item as? URL, let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                    continuation.resume(returning: image.jpegData(compressionQuality: 0.78))
                } else if let data = item as? Data, let image = UIImage(data: data) {
                    continuation.resume(returning: image.jpegData(compressionQuality: 0.78))
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func extractTextFromFileURL(_ url: URL) -> String? {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        if url.pathExtension.lowercased() == "pdf", let doc = PDFDocument(url: url) {
            var pages: [String] = []
            for idx in 0..<min(doc.pageCount, 12) {
                if let pageText = doc.page(at: idx)?.string, !pageText.isEmpty {
                    pages.append(pageText)
                }
            }
            let joined = pages.joined(separator: "\n\n")
            return joined.isEmpty ? nil : String(joined.prefix(12_000))
        }

        if let data = try? Data(contentsOf: url),
           let str = String(data: data, encoding: .utf8),
           !str.isEmpty {
            return String(str.prefix(12_000))
        }
        return nil
    }
}
