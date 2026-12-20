import SwiftUI

struct PromptPresetsView: View {
    @Environment(SettingsStore.self) private var settings
    @State private var editorPreset: PromptPreset?
    @State private var isCreating = false
    @State private var showResetAlert = false

    var body: some View {
        List {
            Section {
                if settings.promptPresets.isEmpty {
                    Text("No hay presets. Crea uno con «+» o restaura los de serie.")
                        .foregroundStyle(AppTheme.secondaryText)
                }
                ForEach(settings.promptPresets) { preset in
                    Button {
                        editorPreset = preset
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: preset.resolvedIcon)
                                .font(.title3)
                                .foregroundStyle(AppTheme.accent)
                                .frame(width: 28, height: 28)
                                .padding(.top, 2)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(preset.name)
                                        .font(.headline)
                                        .foregroundStyle(AppTheme.primaryText)
                                    if preset.isBuiltIn {
                                        Text("Serie")
                                            .font(.caption2.weight(.medium))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(AppTheme.surface)
                                            .foregroundStyle(AppTheme.secondaryText)
                                            .clipShape(Capsule())
                                    }
                                }
                                if let subtitle = preset.subtitle, !subtitle.isEmpty {
                                    Text(subtitle)
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.accent)
                                }
                                Text(preset.prompt)
                                    .font(.footnote)
                                    .foregroundStyle(AppTheme.secondaryText)
                                    .lineLimit(3)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            settings.deletePromptPreset(preset.id)
                        } label: {
                            Label("Eliminar", systemImage: "trash")
                        }
                        Button {
                            settings.duplicatePromptPreset(preset)
                        } label: {
                            Label("Duplicar", systemImage: "doc.on.doc")
                        }
                        .tint(.indigo)
                    }
                }
            } header: {
                Text("Todos los presets (editables)")
            } footer: {
                Text("Toca cualquier preset —incluso los de serie— para editar su nombre, icono, descripción o instrucciones. Desliza para duplicar o eliminar.")
            }

            Section {
                Button(role: .destructive) {
                    showResetAlert = true
                } label: {
                    Label("Restaurar presets de serie", systemImage: "arrow.counterclockwise")
                }
            } footer: {
                Text("Restaura los 5 presets incluidos con su texto original sin borrar los tuyos personalizados.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle("Presets de prompt")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isCreating = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Nuevo preset")
            }
        }
        .sheet(isPresented: $isCreating) {
            PromptPresetEditorView(preset: nil)
        }
        .sheet(item: $editorPreset) { preset in
            PromptPresetEditorView(preset: preset)
        }
        .alert("Restaurar presets de serie", isPresented: $showResetAlert) {
            Button("Cancelar", role: .cancel) {}
            Button("Restaurar", role: .destructive) {
                settings.resetPromptPresetsToDefaults()
            }
        } message: {
            Text("Los presets de serie volverán a su texto original. Tus presets propios se conservarán.")
        }
    }
}

struct PromptPresetEditorView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var preset: PromptPreset?

    @State private var name = ""
    @State private var icon = "sparkles"
    @State private var subtitle = ""
    @State private var prompt = ""

    private let suggestedIcons = [
        "sparkles", "chevron.left.forwardslash.chevron.right", "checkmark.seal",
        "doc.text.magnifyingglass", "character.book.closed", "pencil.and.outline",
        "brain.head.profile", "lightbulb", "terminal", "globe", "book", "bolt"
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Identidad") {
                    TextField("Nombre", text: $name)
                    TextField("Descripción breve (opcional)", text: $subtitle)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(suggestedIcons, id: \.self) { symbol in
                                Button {
                                    icon = symbol
                                } label: {
                                    Image(systemName: symbol)
                                        .font(.title3)
                                        .frame(width: 38, height: 38)
                                        .background(icon == symbol ? AppTheme.accent.opacity(0.2) : AppTheme.surface)
                                        .foregroundStyle(icon == symbol ? AppTheme.accent : AppTheme.secondaryText)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Instrucciones del prompt") {
                    TextEditor(text: $prompt)
                        .frame(minHeight: 180)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle(preset == nil ? "Nuevo preset" : "Editar preset")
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
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                name = preset?.name ?? ""
                icon = preset?.resolvedIcon ?? "sparkles"
                subtitle = preset?.subtitle ?? ""
                prompt = preset?.prompt ?? ""
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSub = subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if var existing = preset {
            existing.name = trimmedName
            existing.prompt = trimmedPrompt
            existing.icon = icon
            existing.subtitle = trimmedSub.isEmpty ? nil : trimmedSub
            settings.updatePromptPreset(existing)
        } else {
            settings.addPromptPreset(
                name: trimmedName,
                prompt: trimmedPrompt,
                icon: icon,
                subtitle: trimmedSub.isEmpty ? nil : trimmedSub
            )
        }
    }
}

struct PromptPresetPicker: View {
    let presets: [PromptPreset]
    let onSelect: (PromptPreset) -> Void

    var body: some View {
        Menu {
            ForEach(presets) { preset in
                Button {
                    onSelect(preset)
                } label: {
                    Label(preset.name, systemImage: preset.resolvedIcon)
                }
            }
        } label: {
            Label("Aplicar preset", systemImage: "text.badge.star")
        }
    }
}
