import A2UICore
import A2UISwiftUI
import BasicCatalogSwiftUI
import Combine
import SwiftUI

@MainActor
final class A2UISurfaceHostModel: ObservableObject {
    @Published private(set) var surfaces: [SurfaceViewModel] = []
    @Published private(set) var renderError: String?

    let catalogs: [Catalog<ComponentImplementation>]
    let defaultCatalogID: String

    private let processor: MessageProcessor
    private var cancellables = Set<AnyCancellable>()
    private var lastLoadedPayload: String?
    var onAction: ((String) -> Void)?

    init() {
        let locale = Locale(identifier: "es_ES")
        let v10 = BasicCatalogImplementation.makeCatalog(version: .v10, locale: locale)
        let v091 = BasicCatalogImplementation.makeCatalog(version: .v091, locale: locale)
        self.catalogs = [v10, v091]
        self.defaultCatalogID = v10.id
        self.processor = MessageProcessor(
            catalogs: [v10, v091],
            validationConfig: .relaxed
        )

        processor.surfaceGroupModel.$surfacesMap
            .receive(on: RunLoop.main)
            .sink { [weak self] map in
                self?.surfaces = map.keys.sorted().compactMap { map[$0] }
            }
            .store(in: &cancellables)

        processor.outboundListener = { [weak self] outbound in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch outbound {
                case .action(let action):
                    let dataModelJSON: String?
                    if let dm = self.processor.getRendererDataModel(surfaceID: action.surfaceID),
                       let data = try? JSONEncoder().encode(dm),
                       let str = String(data: data, encoding: .utf8) {
                        dataModelJSON = str
                    } else {
                        dataModelJSON = nil
                    }
                    let formatted = A2UIPromptBuilder.formatActionMessage(
                        action: action,
                        dataModelJSON: dataModelJSON
                    )
                    self.onAction?(formatted)
                case .error(let err):
                    if self.surfaces.allSatisfy({ $0.rootNode == nil }) {
                        self.renderError = String(describing: err)
                    }
                default:
                    break
                }
            }
        }
    }

    func loadIfNeeded(rawJSON: String) {
        let normalized = Self.normalizePayload(rawJSON)
        guard normalized != lastLoadedPayload else { return }
        lastLoadedPayload = normalized
        renderError = nil

        for id in Array(processor.surfaceGroupModel.surfacesMap.keys) {
            processor.surfaceGroupModel.removeSurface(id: id)
        }

        do {
            let messages = try Self.decodeMessages(from: normalized)
            guard !messages.isEmpty else {
                renderError = "El bloque A2UI no contiene mensajes."
                return
            }
            processor.process(messages: messages)
            let active = processor.surfaceGroupModel.surfacesMap.keys
                .sorted()
                .compactMap { processor.surfaceGroupModel.surfacesMap[$0] }
            self.surfaces = active
            if active.isEmpty || active.allSatisfy({ $0.rootNode == nil }) {
                renderError = "La superficie A2UI no definió un nodo raíz válido."
            }
        } catch {
            renderError = error.localizedDescription
        }
    }

    private struct SampleMessagesWrapper: Decodable {
        let messages: [AgentToRendererMessage]
    }

    private static func normalizePayload(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.replacingOccurrences(of: #""version"\s*:\s*"v1\.0""#, with: #""version": "1.0""#, options: .regularExpression)
        text = text.replacingOccurrences(of: #""version"\s*:\s*"v0\.9\.1""#, with: #""version": "0.9.1""#, options: .regularExpression)
        guard let data = text.data(using: .utf8),
              let jsonObj = try? JSONSerialization.jsonObject(with: data),
              var messages = jsonObj as? [[String: Any]] else {
            return text
        }
        var choicePickerKeys = Set<String>()
        for msg in messages {
            if let upd = msg["updateComponents"] as? [String: Any],
               let comps = upd["components"] as? [[String: Any]] {
                for comp in comps where (comp["component"] as? String) == "ChoicePicker" {
                    if let val = comp["value"] as? [String: Any],
                       let path = val["@path"] as? String {
                        let key = path.hasPrefix("/") ? String(path.dropFirst()) : path
                        if !key.contains("/") { choicePickerKeys.insert(key) }
                    }
                }
            }
        }
        var mutated = false
        for i in messages.indices {
            if var cs = messages[i]["createSurface"] as? [String: Any] {
                if cs["catalogId"] == nil {
                    cs["catalogId"] = A2UIPromptBuilder.catalogURI
                    mutated = true
                }
                if var dm = cs["dataModel"] as? [String: Any] {
                    for key in choicePickerKeys {
                        if let strVal = dm[key] as? String {
                            dm[key] = strVal.isEmpty ? [] : [strVal]
                            mutated = true
                        }
                    }
                    cs["dataModel"] = dm
                }
                messages[i]["createSurface"] = cs
            }
            if var udm = messages[i]["updateDataModel"] as? [String: Any],
               var val = udm["value"] as? [String: Any] {
                for key in choicePickerKeys {
                    if let strVal = val[key] as? String {
                        val[key] = strVal.isEmpty ? [] : [strVal]
                        mutated = true
                    }
                }
                udm["value"] = val
                messages[i]["updateDataModel"] = udm
            }
        }
        if mutated,
           let outData = try? JSONSerialization.data(withJSONObject: messages),
           let outStr = String(data: outData, encoding: .utf8) {
            return outStr
        }
        return text
    }

    private static func decodeMessages(from raw: String) throws -> [AgentToRendererMessage] {
        guard let data = raw.data(using: .utf8) else {
            throw NSError(domain: "A2UI", code: 1, userInfo: [NSLocalizedDescriptionKey: "Codificación UTF-8 no válida."])
        }
        let decoder = JSONDecoder()

        if let array = try? decoder.decode([AgentToRendererMessage].self, from: data) {
            return array
        }
        if let single = try? decoder.decode(AgentToRendererMessage.self, from: data) {
            return [single]
        }
        if let wrapped = try? decoder.decode(SampleMessagesWrapper.self, from: data) {
            return wrapped.messages
        }

        let lines = raw.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if lines.count > 1 {
            var decoded: [AgentToRendererMessage] = []
            for line in lines {
                if let lineData = line.data(using: .utf8),
                   let msg = try? decoder.decode(AgentToRendererMessage.self, from: lineData) {
                    decoded.append(msg)
                }
            }
            if !decoded.isEmpty {
                return decoded
            }
        }

        if raw.hasPrefix("[") {
            _ = try decoder.decode([AgentToRendererMessage].self, from: data)
        } else {
            _ = try decoder.decode(AgentToRendererMessage.self, from: data)
        }
        return []
    }
}

struct A2UIBubbleSurfaceView: View {
    let rawJSON: String
    let isComplete: Bool
    var onAction: ((String) -> Void)?

    @StateObject private var host = A2UISurfaceHostModel()
    @State private var showRawFallback = false

    var body: some View {
        Group {
            if !isComplete {
                loadingCard
            } else if let error = host.renderError {
                fallbackCard(error: error)
            } else if !host.surfaces.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles.rectangle.stack")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.accent)
                        Text("Interfaz A2UI v1.0")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.secondaryText)
                        Spacer()
                    }
                    .padding(.horizontal, 2)

                    ForEach(host.surfaces, id: \.surfaceID) { vm in
                        Surface(
                            viewModel: vm,
                            catalogs: host.catalogs,
                            defaultCatalogID: host.defaultCatalogID
                        )
                    }
                }
            } else {
                loadingCard
            }
        }
        .onAppear {
            host.onAction = onAction
            if isComplete {
                host.loadIfNeeded(rawJSON: rawJSON)
            }
        }
        .onChange(of: isComplete) { _, complete in
            host.onAction = onAction
            if complete {
                host.loadIfNeeded(rawJSON: rawJSON)
            }
        }
        .onChange(of: rawJSON) { _, newValue in
            host.onAction = onAction
            if isComplete {
                host.loadIfNeeded(rawJSON: newValue)
            }
        }
    }

    private var loadingCard: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
            Text("Generando interfaz A2UI…")
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondaryText)
            Spacer()
        }
        .padding(12)
        .background(AppTheme.background.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AppTheme.hairline, lineWidth: 1)
        )
    }

    private func fallbackCard(error: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showRawFallback.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No se pudo renderizar la interfaz A2UI")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.primaryText)
                        Text(error)
                            .font(.caption2)
                            .foregroundStyle(AppTheme.secondaryText)
                            .lineLimit(2)
                    }
                    Spacer()
                    Image(systemName: showRawFallback ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }
            .buttonStyle(.plain)

            if showRawFallback {
                ScrollView(.horizontal, showsIndicators: true) {
                    Text(rawJSON)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(AppTheme.secondaryText)
                        .textSelection(.enabled)
                }
                .padding(8)
                .background(AppTheme.background)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .padding(12)
        .background(AppTheme.background.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AppTheme.hairline, lineWidth: 1)
        )
    }
}
