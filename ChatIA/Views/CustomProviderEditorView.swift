import SwiftUI

struct CustomProviderEditorView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var existing: StoredCustomProvider?

    @State private var name = ""
    @State private var format: APIFormat = .openAICompatible
    @State private var baseURL = "http://127.0.0.1:11434/v1"
    @State private var apiKey = ""
    @State private var apiKeyOptional = true
    @State private var defaultModel = ""
    @State private var models: [String] = []
    @State private var newModel = ""
    @State private var providerID = UUID().uuidString

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nombre", text: $name)
                    Picker("Formato de API", selection: $format) {
                        ForEach(APIFormat.allCases) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    TextField("URL base", text: $baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    Toggle("La clave de API es opcional", isOn: $apiKeyOptional)
                    SecureField(format == .anthropicMessages ? "sk-ant-..." : "sk-...", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Proveedor")
                } footer: {
                    Text("Úsalo con Ollama, LM Studio, vLLM, Groq, xAI u otro servicio compatible. Si marcas la clave como opcional, podrás enviar mensajes aunque esté vacía. La clave se guarda solo en el Llavero.")
                }

                Section {
                    TextField("Modelo por defecto", text: $defaultModel)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    ForEach(models, id: \.self) { model in
                        HStack {
                            Text(model)
                            Spacer()
                            Button(role: .destructive) {
                                models.removeAll { $0 == model }
                            } label: {
                                Image(systemName: "trash")
                            }
                        }
                    }

                    HStack {
                        TextField("Añadir identificador de modelo", text: $newModel)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Añadir") {
                            addModel()
                        }
                        .disabled(newModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } header: {
                    Text("Modelos")
                } footer: {
                    Text("Puedes escribir los identificadores a mano y, después de guardar, obtener la lista en vivo con Obtener modelos.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle(existing == nil ? "Nuevo proveedor" : "Editar proveedor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        save()
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear(perform: load)
        }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func load() {
        guard let existing else { return }
        providerID = existing.id
        name = existing.name
        format = existing.format
        baseURL = existing.baseURL
        apiKeyOptional = existing.apiKeyOptional
        defaultModel = existing.defaultModel
        models = existing.models
        apiKey = settings.apiKey(for: ProviderID(rawValue: existing.id))
    }

    private func addModel() {
        let trimmed = newModel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !models.contains(trimmed) {
            models.append(trimmed)
        }
        if defaultModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            defaultModel = trimmed
        }
        newModel = ""
    }

    private func save() {
        let stored = StoredCustomProvider(
            id: providerID,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            format: format,
            baseURL: baseURL,
            defaultModel: defaultModel,
            models: models,
            apiKeyOptional: apiKeyOptional
        )
        settings.upsertCustomProvider(stored, apiKey: apiKey)
    }
}
