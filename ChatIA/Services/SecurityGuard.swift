import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum SecurityGuard {
    /// Valida que la URL del endpoint use HTTPS, salvo direcciones locales/loopback
    /// (localhost, 127.0.0.1, ::1 o .local) usadas por servidores locales como Ollama o LM Studio.
    static func validateEndpointURL(_ url: URL) throws {
        guard let scheme = url.scheme?.lowercased() else {
            throw APIClientError.invalidBaseURL
        }
        if scheme == "https" {
            guard let host = url.host, !host.isEmpty else {
                throw APIClientError.invalidBaseURL
            }
            return
        }
        if scheme == "http" {
            let host = (url.host ?? "").lowercased()
            if isLocalHost(host) {
                return
            }
            throw APIClientError.insecureEndpoint
        }
        throw APIClientError.invalidBaseURL
    }

    static func isLocalHost(_ host: String) -> Bool {
        let h = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if h == "localhost" || h == "127.0.0.1" || h == "::1" || h == "[::1]" {
            return true
        }
        if h.hasSuffix(".local") {
            return true
        }
        return false
    }

    static func isEndpointSecureOrLocal(_ urlString: String) -> Bool {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed) else { return false }
        do {
            try validateEndpointURL(url)
            return true
        } catch {
            return false
        }
    }

    /// Elimina posibles claves de API o tokens Bearer de mensajes de error o texto visible.
    static func redactSecrets(in text: String) -> String {
        guard !text.isEmpty else { return text }
        let patterns: [(String, String, NSRegularExpression.Options)] = [
            (#"(?i)Bearer\s+[^\s"'>)]+"#, "Bearer [CLAVE OCULTA]", []),
            (#"\bsk-ant-[A-Za-z0-9_\-]{8,}"#, "[CLAVE OCULTA]", []),
            (#"\bsk-or-[A-Za-z0-9_\-]{8,}"#, "[CLAVE OCULTA]", []),
            (#"\bsk-[A-Za-z0-9_\-]{8,}"#, "[CLAVE OCULTA]", []),
            (#"\blrsk-[A-Za-z0-9_\-]{8,}"#, "[CLAVE OCULTA]", []),
            (#"\btvly-[A-Za-z0-9_\-]{8,}"#, "[CLAVE OCULTA]", []),
            (#"\bBSA[A-Za-z0-9_\-]{8,}"#, "[CLAVE OCULTA]", [])
        ]
        var result = text
        for (pattern, replacement, options) in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: options) {
                let range = NSRange(result.startIndex..<result.endIndex, in: result)
                result = regex.stringByReplacingMatches(in: result, options: [], range: range, withTemplate: replacement)
            }
        }
        return result
    }

    /// Devuelve una huella segura para mostrar en UI sin exponer la clave.
    static func maskedFingerprint(for key: String) -> String? {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.count >= 8 {
            return "Guardada en Llavero (••••\(trimmed.suffix(4)))"
        }
        return "Guardada en Llavero"
    }
}

#if !os(Linux)
final class SecureRedirectDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    private static let sensitiveHeaderNames = Set([
        "authorization",
        "x-api-key",
        "api-key",
        "cookie"
    ])

    /// Elimina cabeceras de autenticación en cualquier redirección a otro host o degradación a HTTP.
    static func sanitizedRedirectRequest(from original: URLRequest?, to proposed: URLRequest) -> URLRequest {
        let originalHost = original?.url?.host?.lowercased()
        let proposedHost = proposed.url?.host?.lowercased()
        let originalScheme = original?.url?.scheme?.lowercased()
        let proposedScheme = proposed.url?.scheme?.lowercased()

        let crossHost = originalHost != nil && proposedHost != originalHost
        let schemeDowngrade = originalScheme == "https" && proposedScheme != "https"

        guard crossHost || schemeDowngrade else {
            return proposed
        }

        var sanitized = proposed
        if let headers = sanitized.allHTTPHeaderFields {
            for key in headers.keys where sensitiveHeaderNames.contains(key.lowercased()) {
                sanitized.setValue(nil, forHTTPHeaderField: key)
            }
        }
        return sanitized
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        let sanitized = Self.sanitizedRedirectRequest(from: task.originalRequest, to: request)
        if let newURL = sanitized.url,
           task.originalRequest?.url?.scheme?.lowercased() == "https",
           newURL.scheme?.lowercased() != "https" {
            // Bloquea degradación de HTTPS a HTTP
            completionHandler(nil)
            return
        }
        completionHandler(sanitized)
    }
}

enum SecureNetworkSession {
    private static let redirectDelegate = SecureRedirectDelegate()

    /// Sesión efímera endurecida: sin caché en disco, sin cookies, sin almacén de credenciales,
    /// TLS 1.2+ mínimo y protección contra robo de cabeceras en redirecciones cross-host.
    static let shared: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.tlsMinimumSupportedProtocolVersion = .TLSv12
        return URLSession(configuration: config, delegate: redirectDelegate, delegateQueue: nil)
    }()
}
#endif
