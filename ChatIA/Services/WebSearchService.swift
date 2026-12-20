import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum WebSearchEngine: String, Codable, CaseIterable, Identifiable, Sendable {
    case duckDuckGo = "duckduckgo"
    case tavily = "tavily"
    case brave = "brave"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .duckDuckGo:
            return "DuckDuckGo (sin clave)"
        case .tavily:
            return "Tavily"
        case .brave:
            return "Brave Search"
        }
    }
}

struct WebSource: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let title: String
    let url: String
    let snippet: String
    let host: String

    init(title: String, url: String, snippet: String = "") {
        let trimmedURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = trimmedURL
        self.url = trimmedURL
        let parsedHost = URL(string: trimmedURL)?.host?.replacingOccurrences(of: "^www\\.", with: "", options: .regularExpression) ?? trimmedURL
        self.host = parsedHost
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.title = trimmedTitle.isEmpty ? parsedHost : trimmedTitle
        self.snippet = snippet.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct WebSearchConfig: Sendable, Equatable {
    let enabled: Bool
    let engine: WebSearchEngine
    let tavilyAPIKey: String
    let braveAPIKey: String
    var maxResults: Int = 15

    static let disabled = WebSearchConfig(enabled: false, engine: .duckDuckGo, tavilyAPIKey: "", braveAPIKey: "")

    var resolvedAPIKey: String {
        switch engine {
        case .duckDuckGo:
            return ""
        case .tavily:
            return tavilyAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        case .brave:
            return braveAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
}

enum WebSearchPromptBuilder {
    static func instructions(referenceDate: Date = .now) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es_ES")
        formatter.dateStyle = .full
        formatter.timeStyle = .none
        let today = formatter.string(from: referenceDate)

        return """
        [Búsqueda web activa — Hoy es \(today)]
        Tienes acceso en vivo a Internet mediante dos herramientas:
        - web_search: úsala cuando necesites datos actuales, noticias, precios, clima, horarios, versiones recientes o verificar hechos que hayan podido cambiar.
        - fetch_url: úsala cuando el usuario comparta un enlace concreto o cuando un extracto de web_search no sea suficiente para responder con precisión.
        Reglas:
        - Haz consultas breves y concretas. Evita llamar a herramientas si la pregunta no requiere datos de Internet.
        - Cita las fuentes consultadas de forma clara (por ejemplo con el nombre del sitio o enlace Markdown).
        - Si además está activo el modo A2UI, puedes combinar los datos encontrados en la web con una interfaz A2UI v1.0 interactiva.
        """
    }
}

enum WebSearchError: LocalizedError, Sendable {
    case emptyQuery
    case invalidURL
    case httpStatus(Int)
    case emptyResponse
    case unsupportedContent

    var errorDescription: String? {
        switch self {
        case .emptyQuery:
            return "La consulta de búsqueda está vacía."
        case .invalidURL:
            return "La URL no es válida (debe empezar por http:// o https://)."
        case .httpStatus(let code):
            return "Error HTTP \(code) al consultar la web."
        case .emptyResponse:
            return "No se obtuvieron resultados de la web."
        case .unsupportedContent:
            return "No se pudo leer el contenido de la página."
        }
    }
}

struct WebSearchService: Sendable {
    static let shared = WebSearchService()

    private static let safariUserAgent =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.2 Mobile/15E148 Safari/604.1"

    var session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func search(
        query: String,
        engine: WebSearchEngine,
        apiKey: String? = nil,
        maxResults: Int = 15
    ) async throws -> [WebSource] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw WebSearchError.emptyQuery }

        let count = min(max(maxResults, 1), 20)
        let trimmedKey = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        switch engine {
        case .tavily where !trimmedKey.isEmpty:
            return try await searchTavily(query: trimmed, apiKey: trimmedKey, maxResults: count)
        case .brave where !trimmedKey.isEmpty:
            return try await searchBrave(query: trimmed, apiKey: trimmedKey, maxResults: count)
        case .duckDuckGo, .tavily, .brave:
            return try await searchDuckDuckGo(query: trimmed, maxResults: count)
        }
    }

    func fetchURL(_ urlString: String, maxChars: Int = 10_000) async throws -> (title: String, url: String, content: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              url.host != nil else {
            throw WebSearchError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue(Self.safariUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,text/plain;q=0.8,*/*;q=0.5", forHTTPHeaderField: "Accept")
        request.setValue("es-ES,es;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw WebSearchError.unsupportedContent
        }
        guard (200...299).contains(http.statusCode) else {
            throw WebSearchError.httpStatus(http.statusCode)
        }

        let finalURL = http.url?.absoluteString ?? trimmed
        let contentType = (http.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
        let rawText = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1)
            ?? ""

        guard !rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw WebSearchError.emptyResponse
        }

        let isPlain = contentType.contains("text/plain")
            || contentType.contains("text/markdown")
            || contentType.contains("application/json")
            || contentType.contains("application/xml")
            || contentType.contains("text/xml")

        if isPlain {
            let clean = Self.truncate(rawText.trimmingCharacters(in: .whitespacesAndNewlines), maxChars: maxChars)
            let host = URL(string: finalURL)?.host ?? finalURL
            return (title: host, url: finalURL, content: clean)
        }

        let extracted = Self.extractTextFromHTML(rawText, maxChars: maxChars)
        let title = extracted.title.isEmpty ? (URL(string: finalURL)?.host ?? finalURL) : extracted.title
        return (title: title, url: finalURL, content: extracted.content)
    }

    // MARK: - DuckDuckGo (HTML + Lite fallback)

    private func searchDuckDuckGo(query: String, maxResults: Int) async throws -> [WebSource] {
        if let htmlResults = try? await queryDuckDuckGoHTML(query: query, maxResults: maxResults),
           !htmlResults.isEmpty {
            return htmlResults
        }
        return try await queryDuckDuckGoLite(query: query, maxResults: maxResults)
    }

    private func queryDuckDuckGoHTML(query: String, maxResults: Int) async throws -> [WebSource] {
        guard let url = URL(string: "https://html.duckduckgo.com/html/") else {
            throw WebSearchError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue(Self.safariUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        request.setValue("es-ES,es;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")

        var components = URLComponents()
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "kl", value: "es-es")
        ]
        request.httpBody = components.percentEncodedQuery?.data(using: .utf8)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw WebSearchError.httpStatus((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        let html = String(data: data, encoding: .utf8) ?? ""
        return Self.parseDuckDuckGoHTML(html, maxResults: maxResults)
    }

    private func queryDuckDuckGoLite(query: String, maxResults: Int) async throws -> [WebSource] {
        guard let url = URL(string: "https://lite.duckduckgo.com/lite/") else {
            throw WebSearchError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue(Self.safariUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        request.setValue("es-ES,es;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")

        var components = URLComponents()
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "kl", value: "es-es")
        ]
        request.httpBody = components.percentEncodedQuery?.data(using: .utf8)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw WebSearchError.httpStatus((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        let html = String(data: data, encoding: .utf8) ?? ""
        return Self.parseDuckDuckGoLite(html, maxResults: maxResults)
    }

    // MARK: - Tavily

    private func searchTavily(query: String, apiKey: String, maxResults: Int) async throws -> [WebSource] {
        guard let url = URL(string: "https://api.tavily.com/search") else {
            throw WebSearchError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        struct TavilyBody: Encodable {
            let api_key: String
            let query: String
            let max_results: Int
            let search_depth: String
        }
        request.httpBody = try JSONEncoder().encode(
            TavilyBody(api_key: apiKey, query: query, max_results: maxResults, search_depth: "basic")
        )

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw WebSearchError.emptyResponse
        }
        guard (200...299).contains(http.statusCode) else {
            throw WebSearchError.httpStatus(http.statusCode)
        }

        struct TavilyResponse: Decodable {
            struct Item: Decodable {
                let title: String?
                let url: String?
                let content: String?
            }
            let results: [Item]?
        }

        let decoded = try JSONDecoder().decode(TavilyResponse.self, from: data)
        let items = decoded.results ?? []
        var sources: [WebSource] = []
        var seen = Set<String>()
        for item in items {
            guard let rawURL = item.url, !rawURL.isEmpty, seen.insert(rawURL).inserted else { continue }
            sources.append(WebSource(title: item.title ?? rawURL, url: rawURL, snippet: item.content ?? ""))
            if sources.count >= maxResults { break }
        }
        return sources
    }

    // MARK: - Brave Search

    private func searchBrave(query: String, apiKey: String, maxResults: Int) async throws -> [WebSource] {
        var components = URLComponents(string: "https://api.search.brave.com/res/v1/web/search")
        components?.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "count", value: String(maxResults))
        ]
        guard let url = components?.url else { throw WebSearchError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue(apiKey, forHTTPHeaderField: "X-Subscription-Token")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw WebSearchError.emptyResponse
        }
        guard (200...299).contains(http.statusCode) else {
            throw WebSearchError.httpStatus(http.statusCode)
        }

        struct BraveResponse: Decodable {
            struct WebBlock: Decodable {
                struct Item: Decodable {
                    let title: String?
                    let url: String?
                    let description: String?
                }
                let results: [Item]?
            }
            let web: WebBlock?
        }

        let decoded = try JSONDecoder().decode(BraveResponse.self, from: data)
        let items = decoded.web?.results ?? []
        var sources: [WebSource] = []
        var seen = Set<String>()
        for item in items {
            guard let rawURL = item.url, !rawURL.isEmpty, seen.insert(rawURL).inserted else { continue }
            sources.append(WebSource(title: item.title ?? rawURL, url: rawURL, snippet: Self.cleanHTMLFragment(item.description ?? "")))
            if sources.count >= maxResults { break }
        }
        return sources
    }

    // MARK: - Tool Execution Helpers

    static let synthesisPrompt = "Ya tienes toda la información recopilada de la web. Redacta ahora la respuesta completa y directa para el usuario citando las fuentes relevantes, sin realizar más búsquedas."

    static func compactSnippet(_ text: String, maxChars: Int = 220) -> String {
        let collapsed = text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard collapsed.count > maxChars else { return collapsed }
        let idx = collapsed.index(collapsed.startIndex, offsetBy: maxChars)
        return String(collapsed[..<idx]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    static func formatCompactSearchOutput(
        query: String,
        sources: [WebSource],
        excludingURLs: Set<String> = []
    ) -> (output: String, newSources: [WebSource]) {
        var seen = excludingURLs
        var unique: [WebSource] = []
        for source in sources {
            let key = source.url.lowercased()
            if seen.insert(key).inserted {
                unique.append(source)
            }
        }
        if unique.isEmpty {
            return ("Todos los resultados para «\(query)» ya se habían consultado en rondas anteriores. Usa la información previa para responder.", [])
        }
        var lines: [String] = ["Resultados web para «\(query)» (\(unique.count) nuevos):"]
        for (idx, source) in unique.enumerated() {
            let snippet = compactSnippet(source.snippet, maxChars: 220)
            lines.append("\(idx + 1). \(source.title) [\(source.host)] — \(source.url)")
            if !snippet.isEmpty {
                lines.append("   \(snippet)")
            }
        }
        return (lines.joined(separator: "\n"), unique)
    }

    func executeTool(
        name: String,
        argumentsJSON: String,
        config: WebSearchConfig,
        excludingURLs: Set<String> = [],
        onStatus: @Sendable (String) -> Void
    ) async -> (output: String, sources: [WebSource]) {
        let args = Self.parseJSONArguments(argumentsJSON)

        switch name {
        case "web_search":
            let query = (args["query"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let configMax = min(max(config.maxResults, 1), 20)
            let maxResults = min(max((args["max_results"] as? Int) ?? configMax, 1), configMax)
            guard !query.isEmpty else {
                return ("Error: falta el parámetro query.", [])
            }
            onStatus("Buscando «\(query)»…")
            do {
                let sources = try await search(
                    query: query,
                    engine: config.engine,
                    apiKey: config.resolvedAPIKey,
                    maxResults: maxResults
                )
                if sources.isEmpty {
                    return ("No se encontraron resultados para «\(query)».", [])
                }
                let compacted = Self.formatCompactSearchOutput(
                    query: query,
                    sources: sources,
                    excludingURLs: excludingURLs
                )
                return (compacted.output, compacted.newSources)
            } catch {
                return ("Error al buscar «\(query)»: \(error.localizedDescription)", [])
            }

        case "fetch_url":
            let rawURL = (args["url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !rawURL.isEmpty else {
                return ("Error: falta el parámetro url.", [])
            }
            let host = URL(string: rawURL)?.host?.replacingOccurrences(of: "^www\\.", with: "", options: .regularExpression) ?? rawURL
            onStatus("Leyendo \(host)…")
            do {
                let page = try await fetchURL(rawURL, maxChars: 6_000)
                let snippet = Self.compactSnippet(page.content, maxChars: 200)
                let source = WebSource(title: page.title, url: page.url, snippet: snippet)
                let formatted = """
                Título: \(page.title)
                URL: \(page.url)

                \(page.content)
                """
                return (formatted, [source])
            } catch {
                return ("Error al leer \(rawURL): \(error.localizedDescription)", [])
            }

        default:
            return ("Herramienta desconocida: \(name)", [])
        }
    }

    // MARK: - HTML Parsing Utilities

    static func parseDuckDuckGoHTML(_ html: String, maxResults: Int = 5) -> [WebSource] {
        let linkPattern = #"<a[^>]*class="[^"]*result__a[^"]*"[^>]*href="([^"]+)"[^>]*>(.*?)</a>"#
        let snippetPattern = #"<(?:a|div)[^>]*class="[^"]*result__snippet[^"]*"[^>]*>(.*?)</(?:a|div)>"#

        let links = regexMatches(pattern: linkPattern, in: html)
        let snippets = regexMatches(pattern: snippetPattern, in: html)

        var results: [WebSource] = []
        var seen = Set<String>()

        for (idx, match) in links.enumerated() {
            guard match.count >= 3 else { continue }
            let rawHref = decodeHTMLEntities(match[1])
            let resolvedURL = decodeDuckDuckGoRedirectURL(rawHref)
            guard isValidResultURL(resolvedURL), seen.insert(resolvedURL).inserted else { continue }

            let title = cleanHTMLFragment(match[2])
            let snippet = idx < snippets.count && snippets[idx].count >= 2
                ? cleanHTMLFragment(snippets[idx][1])
                : ""

            results.append(WebSource(title: title, url: resolvedURL, snippet: snippet))
            if results.count >= maxResults { break }
        }
        return results
    }

    static func parseDuckDuckGoLite(_ html: String, maxResults: Int = 5) -> [WebSource] {
        let patternA = #"<a[^>]*href=['"]([^'"]+)['"][^>]*class=['"][^'"]*result-link[^'"]*['"][^>]*>(.*?)</a>"#
        let patternB = #"<a[^>]*class=['"][^'"]*result-link[^'"]*['"][^>]*href=['"]([^'"]+)['"][^>]*>(.*?)</a>"#
        let snippetPattern = #"<td[^>]*class=['"][^'"]*result-snippet[^'"]*['"][^>]*>(.*?)</td>"#

        var links = regexMatches(pattern: patternA, in: html)
        if links.isEmpty {
            links = regexMatches(pattern: patternB, in: html)
        }
        let snippets = regexMatches(pattern: snippetPattern, in: html)

        var results: [WebSource] = []
        var seen = Set<String>()

        for (idx, match) in links.enumerated() {
            guard match.count >= 3 else { continue }
            let rawHref = decodeHTMLEntities(match[1])
            let resolvedURL = decodeDuckDuckGoRedirectURL(rawHref)
            guard isValidResultURL(resolvedURL), seen.insert(resolvedURL).inserted else { continue }

            let title = cleanHTMLFragment(match[2])
            let snippet = idx < snippets.count && snippets[idx].count >= 2
                ? cleanHTMLFragment(snippets[idx][1])
                : ""

            results.append(WebSource(title: title, url: resolvedURL, snippet: snippet))
            if results.count >= maxResults { break }
        }
        return results
    }

    static func decodeDuckDuckGoRedirectURL(_ raw: String) -> String {
        var normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized.hasPrefix("//") {
            normalized = "https:" + normalized
        } else if normalized.hasPrefix("/") {
            normalized = "https://duckduckgo.com" + normalized
        }
        if let components = URLComponents(string: normalized),
           components.path.contains("/l/"),
           let uddg = components.queryItems?.first(where: { $0.name == "uddg" })?.value,
           !uddg.isEmpty {
            return uddg
        }
        return normalized
    }

    static func extractTextFromHTML(_ html: String, maxChars: Int = 10_000) -> (title: String, content: String) {
        let titleMatch = regexMatches(pattern: #"<title[^>]*>(.*?)</title>"#, in: html).first
        let title = titleMatch.flatMap { $0.count >= 2 ? cleanHTMLFragment($0[1]) : nil } ?? ""

        var cleaned = html
        let stripTags = ["script", "style", "noscript", "svg", "nav", "footer"]
        for tag in stripTags {
            cleaned = replacingRegex(
                pattern: "<\(tag)\\b[^>]*>[\\s\\S]*?</\(tag)>",
                in: cleaned,
                with: " "
            )
        }
        cleaned = replacingRegex(pattern: #"<!--[\s\S]*?-->"#, in: cleaned, with: " ")
        cleaned = replacingRegex(pattern: #"<(?:br|hr)\s*/?>"#, in: cleaned, with: "\n")
        cleaned = replacingRegex(pattern: #"</(?:p|div|li|h[1-6]|tr|section|article|blockquote)>"#, in: cleaned, with: "\n")
        cleaned = replacingRegex(pattern: #"<[^>]+>"#, in: cleaned, with: " ")
        cleaned = decodeHTMLEntities(cleaned)

        let lines = cleaned
            .components(separatedBy: .newlines)
            .map { $0.replacingOccurrences(of: #"[ \t]+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let joined = lines.joined(separator: "\n")
        return (title: title, content: truncate(joined, maxChars: maxChars))
    }

    static func cleanHTMLFragment(_ fragment: String) -> String {
        let noTags = replacingRegex(pattern: #"<[^>]+>"#, in: fragment, with: " ")
        let decoded = decodeHTMLEntities(noTags)
        return decoded
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func decodeHTMLEntities(_ text: String) -> String {
        var result = text
        let named: [(String, String)] = [
            ("&amp;", "&"),
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&quot;", "\""),
            ("&#39;", "'"),
            ("&apos;", "'"),
            ("&nbsp;", " "),
            ("&ndash;", "–"),
            ("&mdash;", "—"),
            ("&hellip;", "…"),
            ("&laquo;", "«"),
            ("&raquo;", "»"),
            ("&euro;", "€")
        ]
        for (entity, replacement) in named {
            result = result.replacingOccurrences(of: entity, with: replacement)
        }

        guard let regex = try? NSRegularExpression(pattern: #"&#(x?[0-9A-Fa-f]+);"#) else {
            return result
        }
        let ns = result as NSString
        let matches = regex.matches(in: result, range: NSRange(location: 0, length: ns.length))
        for match in matches.reversed() {
            guard match.numberOfRanges >= 2 else { continue }
            let codeStr = ns.substring(with: match.range(at: 1))
            let scalarValue: UInt32?
            if codeStr.lowercased().hasPrefix("x") {
                scalarValue = UInt32(codeStr.dropFirst(), radix: 16)
            } else {
                scalarValue = UInt32(codeStr, radix: 10)
            }
            if let value = scalarValue, let scalar = UnicodeScalar(value) {
                if let swiftRange = Range(match.range, in: result) {
                    result.replaceSubrange(swiftRange, with: String(scalar))
                }
            }
        }
        return result
    }

    private static func isValidResultURL(_ urlString: String) -> Bool {
        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host?.lowercased(),
              !host.isEmpty else {
            return false
        }
        if host.contains("duckduckgo.com") && (url.path.contains("/y.js") || url.path.contains("/ac/")) {
            return false
        }
        return true
    }

    private static func truncate(_ text: String, maxChars: Int) -> String {
        guard text.count > maxChars else { return text }
        let idx = text.index(text.startIndex, offsetBy: maxChars)
        return String(text[..<idx]) + "\n… [contenido truncado]"
    }

    private static func parseJSONArguments(_ raw: String) -> [String: Any] {
        guard let data = raw.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return obj
    }

    private static func regexMatches(pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(
            pattern: pattern,
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) else {
            return []
        }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { match in
            (0..<match.numberOfRanges).map { idx in
                let range = match.range(at: idx)
                return range.location == NSNotFound ? "" : ns.substring(with: range)
            }
        }
    }

    private static func replacingRegex(pattern: String, in text: String, with replacement: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: pattern,
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) else {
            return text
        }
        let range = NSRange(location: 0, length: (text as NSString).length)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: replacement)
    }
}
