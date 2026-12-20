import SwiftUI

struct ModelSelectionView: View {
    @Binding var modelID: String
    var presetModels: [String]
    var fetchedModels: [String]
    var isFetching: Bool
    var fetchError: String?
    var onFetch: () -> Void

    @State private var customModel = ""
    @State private var useCustom = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Modelo", selection: pickerSelection) {
                ForEach(availableChoices, id: \.self) { id in
                    Text(label(for: id)).tag(id)
                }
                Text("Personalizado…").tag(customTag)
            }
            .pickerStyle(.menu)

            if useCustom || !availableChoices.contains(modelID) {
                TextField("Identificador del modelo", text: $customModel)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: customModel) { _, newValue in
                        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            modelID = trimmed
                        }
                    }
            }

            Button {
                onFetch()
            } label: {
                if isFetching {
                    ProgressView()
                        .controlSize(.small)
                    Text("Obteniendo modelos…")
                } else {
                    Label("Obtener modelos", systemImage: "arrow.triangle.2.circlepath")
                }
            }
            .disabled(isFetching)

            if let fetchError, !fetchError.isEmpty {
                Text(fetchError)
                    .font(.footnote)
                    .foregroundStyle(.red)
            } else if !fetchedModels.isEmpty {
                Text("Se cargaron \(fetchedModels.count) modelos desde el servidor.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
        .onAppear {
            syncCustomState()
        }
        .onChange(of: modelID) { _, _ in
            syncCustomState()
        }
    }

    private let customTag = "__custom__"

    private var availableChoices: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for id in presetModels + fetchedModels {
            if seen.insert(id).inserted {
                result.append(id)
            }
        }
        return result
    }

    private var pickerSelection: Binding<String> {
        Binding(
            get: {
                if useCustom || !availableChoices.contains(modelID) {
                    return customTag
                }
                return modelID
            },
            set: { newValue in
                if newValue == customTag {
                    useCustom = true
                    if customModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        customModel = modelID
                    }
                } else {
                    useCustom = false
                    modelID = newValue
                }
            }
        )
    }

    private func label(for id: String) -> String {
        if id.localizedCaseInsensitiveContains("abliterated") {
            return "\(id) · abliterated"
        }
        return id
    }

    private func syncCustomState() {
        if availableChoices.contains(modelID) {
            if !useCustom {
                customModel = modelID
            }
        } else {
            useCustom = true
            customModel = modelID
        }
    }
}
