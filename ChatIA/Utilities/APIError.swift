import Foundation

enum APIClientError: LocalizedError, Equatable {
    case invalidBaseURL
    case insecureEndpoint
    case missingAPIKey
    case unauthorized
    case forbidden
    case notFound
    case rateLimited
    case server(status: Int, message: String?)
    case http(status: Int, message: String?)
    case network(String)
    case decoding
    case cancelled
    case emptyModels
    case streamFailed(String)
    case imageProcessing

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "La URL base no es válida. Revisa el valor en Ajustes."
        case .insecureEndpoint:
            return "Conexión bloqueada: usa HTTPS para proteger tu clave de API (solo se permite HTTP en localhost o red .local)."
        case .missingAPIKey:
            return "Falta la clave de API. Configúrala en Ajustes para continuar."
        case .unauthorized:
            return "Clave de API no válida o sin autorización. Comprueba la clave en Ajustes."
        case .forbidden:
            return "Acceso denegado. Esta clave no tiene permiso para usar el modelo o el servicio."
        case .notFound:
            return "No se encontró el endpoint. Revisa la URL base; suele terminar en /v1."
        case .rateLimited:
            return "Límite de peticiones alcanzado. Espera un momento e inténtalo de nuevo."
        case .server(let status, let message):
            if let message, !message.isEmpty {
                return "El servidor devolvió un error (\(status)): \(message)"
            }
            return "El servidor devolvió un error (\(status)). Inténtalo más tarde."
        case .http(let status, let message):
            if let message, !message.isEmpty {
                return "Error del servicio (\(status)): \(message)"
            }
            return "Error del servicio (\(status))."
        case .network(let detail):
            if detail.isEmpty {
                return "No se pudo conectar con el servidor. Comprueba la URL base y tu conexión."
            }
            return "No se pudo conectar con el servidor. \(detail)"
        case .decoding:
            return "La respuesta del servidor no tiene un formato válido."
        case .cancelled:
            return "Se canceló la generación."
        case .emptyModels:
            return "El servidor no devolvió ningún modelo."
        case .streamFailed(let message):
            return message
        case .imageProcessing:
            return "No se pudo procesar la imagen. Prueba con otra foto."
        }
    }

    static func fromHTTPStatus(_ status: Int, body: Data) -> APIClientError {
        let message = extractMessage(from: body)
        switch status {
        case 401:
            return .unauthorized
        case 403:
            return .forbidden
        case 404:
            return .notFound
        case 429:
            return .rateLimited
        case 500...599:
            return .server(status: status, message: message)
        default:
            return .http(status: status, message: message)
        }
    }

    static func fromURLError(_ error: URLError) -> APIClientError {
        switch error.code {
        case .cancelled:
            return .cancelled
        case .notConnectedToInternet, .networkConnectionLost:
            return .network("No hay conexión a internet.")
        case .timedOut:
            return .network("Se agotó el tiempo de espera.")
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            return .network("No se encontró el servidor. Revisa la URL base.")
        case .secureConnectionFailed, .serverCertificateUntrusted:
            return .network("Falló la conexión segura con el servidor.")
        default:
            return .network(error.localizedDescription)
        }
    }

    static func extractMessage(from data: Data) -> String? {
        guard !data.isEmpty else { return nil }
        if let envelope = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data) {
            if let message = envelope.error?.message?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
                return SecurityGuard.redactSecrets(in: message)
            }
            if let message = envelope.message?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
                return SecurityGuard.redactSecrets(in: message)
            }
        }
        if let text = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !text.isEmpty,
           text.count < 400 {
            return SecurityGuard.redactSecrets(in: text)
        }
        return nil
    }
}

enum UserFacingError {
    static func message(for error: Error) -> String {
        let raw: String
        if let api = error as? APIClientError {
            raw = api.errorDescription ?? "Ha ocurrido un error."
        } else if let url = error as? URLError {
            raw = APIClientError.fromURLError(url).errorDescription ?? "Ha ocurrido un error de red."
        } else if error is CancellationError {
            raw = APIClientError.cancelled.errorDescription ?? "Se canceló la generación."
        } else {
            raw = error.localizedDescription
        }
        return SecurityGuard.redactSecrets(in: raw)
    }
}
