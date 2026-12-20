import Foundation

/// Evento SSE de la API de Chat Completions.
enum SSEEvent: Equatable, Sendable {
    case data(String)
    case done
}

/// Parser incremental de Server-Sent Events de OpenAI.
/// Acepta fragmentos arbitrarios (incluidos cortes a mitad de línea o de un carácter UTF-8)
/// y emite payloads `data:` y el marcador `[DONE]`.
struct SSEParser: Sendable {
    private var buffer = Data()

    mutating func append(_ text: String) -> [SSEEvent] {
        append(Data(text.utf8))
    }

    mutating func append(_ data: Data) -> [SSEEvent] {
        buffer.append(data)
        return drain(flushRemainder: false)
    }

    /// Vacía el búfer al cerrar el stream, por si el último evento no terminó en salto de línea.
    mutating func finish() -> [SSEEvent] {
        drain(flushRemainder: true)
    }

    private mutating func drain(flushRemainder: Bool) -> [SSEEvent] {
        var events: [SSEEvent] = []
        let newline = UInt8(ascii: "\n")

        while let newlineIndex = buffer.firstIndex(of: newline) {
            let lineData = buffer.subdata(in: buffer.startIndex..<newlineIndex)
            buffer.removeSubrange(buffer.startIndex...newlineIndex)
            if let event = Self.parse(lineData: lineData) {
                events.append(event)
            }
        }

        if flushRemainder, !buffer.isEmpty {
            let lineData = buffer
            buffer.removeAll(keepingCapacity: false)
            if let event = Self.parse(lineData: lineData) {
                events.append(event)
            }
        }

        return events
    }

    static func parse(lineData: Data) -> SSEEvent? {
        var data = lineData
        if data.last == UInt8(ascii: "\r") {
            data.removeLast()
        }
        guard let line = String(data: data, encoding: .utf8) else { return nil }
        return parse(line: line)
    }

    static func parse(line: String) -> SSEEvent? {
        if line.isEmpty { return nil }
        if line.hasPrefix(":") { return nil }
        guard line.hasPrefix("data:") else { return nil }

        var payload = String(line.dropFirst(5))
        if payload.hasPrefix(" ") {
            payload.removeFirst()
        }
        if payload == "[DONE]" {
            return .done
        }
        if payload.isEmpty {
            return nil
        }
        return .data(payload)
    }
}

enum ChatStreamDecoder {
    /// Extrae el fragmento de texto de un chunk JSON de streaming.
    static func deltaText(from payload: String) -> String? {
        guard let data = payload.data(using: .utf8) else { return nil }
        guard let chunk = try? JSONDecoder().decode(ChatCompletionChunk.self, from: data) else {
            return nil
        }
        if let message = chunk.error?.message, !message.isEmpty {
            return nil
        }
        let text = chunk.choices?.first?.delta?.content
        guard let text, !text.isEmpty else { return nil }
        return text
    }

    static func streamErrorMessage(from payload: String) -> String? {
        guard let data = payload.data(using: .utf8) else { return nil }
        guard let chunk = try? JSONDecoder().decode(ChatCompletionChunk.self, from: data) else {
            return nil
        }
        let message = chunk.error?.message?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let message, !message.isEmpty else { return nil }
        return message
    }
}
