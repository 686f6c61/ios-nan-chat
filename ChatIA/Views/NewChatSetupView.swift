import SwiftUI

struct NewChatSetupView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var onCreate: (ProviderID, String, String?, PromptPreset?) -> Void

    @State private var providerID: ProviderID = .nanBuilders
    @State private var modelID = ""
    @State private var selectedPresetID: UUID?
    @State private var systemPrompt = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Proveedor y modelo") {
                    Picker("Proveedor", selection: $providerID) {
                        ForEach(settings.allProfiles) { profile in
                            Text(profile.displayName).tag(profile.id)
                        }
                    }
                    .onChange(of: providerID) { _, newValue in
                        modelID = settings.defaultModel(for: newValue)
                    }

                    ModelSelectionView(
                        modelID: $modelID,
                        presetModels: settings.visibleModels(for: providerID, alwaysInclude: modelID),
                        fetchedModels: [],
                        isFetching: settings.isFetchingModels && settings.fetchingProviderID == providerID,
                        fetchError: settings.modelsFetchError,
                        onFetch: {
                            Task { await settings.fetchModels(for: providerID) }
                        }
                    )
                }

                Section("Prompt del sistema") {
                    PromptPresetPicker(presets: settings.allPromptPresets) { preset in
                        selectedPresetID = preset.id
                        systemPrompt = preset.prompt
                    }
                    TextEditor(text: $systemPrompt)
                        .frame(minHeight: 120)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle("Nueva conversación")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Crear") {
                        let prompt = systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
                        let matchedPreset = settings.promptPresets.first(where: { $0.id == selectedPresetID && $0.prompt == prompt })
                        onCreate(providerID, modelID, prompt.isEmpty ? nil : prompt, matchedPreset)
                        dismiss()
                    }
                }
            }
            .onAppear {
                providerID = settings.selectedProviderID
                modelID = settings.defaultModel(for: providerID)
                systemPrompt = settings.defaultSystemPrompt
            }
        }
    }
}
