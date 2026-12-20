import SwiftUI

struct WritingStyleSettingsView: View {
    @Environment(SettingsStore.self) private var settings

    var body: some View {
        @Bindable var settings = settings

        Form {
            Section {
                Picker("Personalidad", selection: $settings.writingStyle.personality) {
                    ForEach(WritingStyleConfig.Personality.allCases) { item in
                        Text(item.displayName).tag(item)
                    }
                }

                if settings.writingStyle.personality == .custom {
                    TextEditor(text: $settings.writingStyle.customPersonality)
                        .frame(minHeight: 100)
                        .overlay(alignment: .topLeading) {
                            if settings.writingStyle.customPersonality.isEmpty {
                                Text("Describe la personalidad que quieres (ej. sarcástico pero útil, estilo ingeniero pragmático…)")
                                    .font(.footnote)
                                    .foregroundStyle(AppTheme.secondaryText)
                                    .padding(.top, 8)
                                    .padding(.leading, 4)
                                    .allowsHitTesting(false)
                            }
                        }
                } else if let instr = settings.writingStyle.personality.instruction {
                    Text(instr)
                        .font(.footnote)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            } header: {
                Text("Personalidad")
            }

            Section {
                Toggle(isOn: $settings.writingStyle.forbidEmDash) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No usar rayas largas (— / –)")
                        Text("Prohíbe em-dash y en-dash; usa comas, paréntesis o puntos.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                }

                Toggle(isOn: $settings.writingStyle.noFiller) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sin saludos ni relleno de IA")
                        Text("Evita «¡Claro!», «Buena pregunta» o cierres genéricos.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                }

                Toggle(isOn: $settings.writingStyle.conciseMode) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Conciso y al grano")
                        Text("Respuestas directas sin rodeos ni repeticiones.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                }

                Toggle(isOn: $settings.writingStyle.spainSpanish) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Español de España natural")
                        Text("Tuteo y expresiones naturales de España.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                }

                Toggle(isOn: $settings.writingStyle.avoidUnnecessaryLists) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Prosa natural (evitar listas innecesarias)")
                        Text("Prioriza párrafos fluidos salvo cuando pidas una lista.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                }
            } header: {
                Text("Reglas rápidas de escritura")
            }

            Section {
                TextEditor(text: $settings.writingStyle.customWritingRules)
                    .frame(minHeight: 110)
            } header: {
                Text("Reglas personalizadas")
            } footer: {
                Text("Se inyectan automáticamente en todos los chats (normales, temporales, Modo Arena y Modo voz).")
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle("Personalidad y escritura")
        .navigationBarTitleDisplayMode(.inline)
    }
}
