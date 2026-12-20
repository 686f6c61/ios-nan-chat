import SwiftData
import SwiftUI

struct ChatSettingsView: View {
    @Bindable var conversation: Conversation
    @Environment(SettingsStore.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var providerID: ProviderID = .nanBuilders
    @State private var useCustomPrompt = false
    @State private var useCustomTemperature = false
    @State private var modelID = ""
    @State private var systemPrompt = ""
    @State private var temperature = 0.7
    @State private var selectedPresetID: UUID? = nil
    @State private var webSearchPreferred: Bool? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section {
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
                } header: {
                    Text("Proveedor y modelo")
                }

                Section {
                    Toggle("Usar un prompt distinto", isOn: $useCustomPrompt)
                    if useCustomPrompt {
                        PromptPresetPicker(presets: settings.allPromptPresets) { preset in
                            selectedPresetID = preset.id
                            systemPrompt = preset.prompt
                            if let temp = preset.temperature {
                                useCustomTemperature = true
                                temperature = temp
                            }
                            if let webPref = preset.webSearchPreferred {
                                webSearchPreferred = webPref
                            }
                        }
                        TextEditor(text: $systemPrompt)
                            .frame(minHeight: 120)
                    } else {
                        Text(settings.defaultSystemPrompt)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                } header: {
                    Text("Prompt del sistema")
                }

                Section {
                    Toggle("Usar otra temperatura", isOn: $useCustomTemperature)
                    if useCustomTemperature {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Temperatura")
                                Spacer()
                                Text(temperature, format: .number.precision(.fractionLength(2)))
                                    .foregroundStyle(AppTheme.secondaryText)
                                    .monospacedDigit()
                            }
                            Slider(value: $temperature, in: 0...2, step: 0.05)
                        }
                    } else {
                        LabeledContent(
                            "Temperatura global",
                            value: settings.defaultTemperature.formatted(.number.precision(.fractionLength(2)))
                        )
                    }
                } header: {
                    Text("Generación")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle("Ajustes del chat")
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
                }
            }
            .onAppear(perform: load)
        }
    }

    private var profile: ProviderProfile {
        settings.profile(for: providerID)
    }

    private func load() {
        providerID = settings.resolvedProvider(for: conversation).id
        modelID = settings.resolvedModel(for: conversation)

        selectedPresetID = conversation.activePresetID
        webSearchPreferred = conversation.webSearchEnabledOverride

        if let override = conversation.systemPromptOverride {
            useCustomPrompt = true
            systemPrompt = override
        } else {
            useCustomPrompt = false
            systemPrompt = settings.defaultSystemPrompt
        }

        if let override = conversation.temperatureOverride {
            useCustomTemperature = true
            temperature = override
        } else {
            useCustomTemperature = false
            temperature = settings.defaultTemperature
        }
    }

    private func save() {
        conversation.providerOverride = providerID.rawValue
        conversation.modelOverride = modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        conversation.systemPromptOverride = useCustomPrompt ? systemPrompt : nil
        conversation.temperatureOverride = useCustomTemperature ? temperature : nil
        if useCustomPrompt,
           let presetID = selectedPresetID,
           let preset = settings.promptPresets.first(where: { $0.id == presetID }),
           preset.prompt == systemPrompt {
            conversation.activePresetID = presetID
        } else if !useCustomPrompt {
            conversation.activePresetID = nil
        } else {
            conversation.activePresetID = nil
        }
        if let webSearchPreferred {
            conversation.webSearchEnabledOverride = webSearchPreferred
        }
        conversation.touch()
        try? modelContext.save()
    }
}
