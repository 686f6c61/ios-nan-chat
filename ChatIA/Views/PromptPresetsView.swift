import SwiftUI

struct PromptPresetsView: View {
    @Environment(SettingsStore.self) private var settings
    @State private var editorPreset: PromptPreset?
    @State private var isCreating = false
    @State private var showResetAlert = false
    @State private var selectedCategory: PresetCategory? = nil

    private var filteredPresets: [PromptPreset] {
        guard let selectedCategory else { return settings.promptPresets }
        return settings.promptPresets.filter { $0.category == selectedCategory }
    }

    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        categoryChip(title: "Todos", icon: "square.grid.2x2", isSelected: selectedCategory == nil) {
                            selectedCategory = nil
                        }
                        ForEach(PresetCategory.allCases) { category in
                            categoryChip(
                                title: category.displayName,
                                icon: category.icon,
                                isSelected: selectedCategory == category
                            ) {
                                selectedCategory = (selectedCategory == category) ? nil : category
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                .listRowBackground(Color.clear)
            }

            Section {
                if filteredPresets.isEmpty {
                    Text(selectedCategory == nil
                         ? "No hay presets. Crea uno con «+» o restaura los de serie."
                         : "No hay presets en esta categoría. Pulsa «+» para crear uno.")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.secondaryText)
                }

                ForEach(filteredPresets) { preset in
                    Button {
                        editorPreset = preset
                    } label: {
                        presetRow(preset)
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
                        .tint(BrandTheme.accent)
                    }
                }
                .onMove { source, destination in
                    guard selectedCategory == nil else { return }
                    settings.movePromptPresets(fromOffsets: source, toOffset: destination)
                }
            } header: {
                Text(selectedCategory == nil ? "Todos los presets (editables)" : selectedCategory!.displayName)
            } footer: {
                Text("Toca cualquier preset para editar instrucciones, temperatura, búsqueda web o plantilla inicial. Desliza para duplicar o eliminar.")
            }

            Section {
                Button(role: .destructive) {
                    showResetAlert = true
                } label: {
                    Label("Restaurar presets de serie", systemImage: "arrow.counterclockwise")
                }
            } footer: {
                Text("Restaura los \(BuiltInPromptPresets.all.count) presets incluidos con su configuración original sin borrar los tuyos.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle("Presets")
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
            PromptPresetEditorView(preset: nil, initialCategory: selectedCategory ?? .general)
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
            Text("Los presets de serie volverán a su configuración original. Tus presets propios se conservarán.")
        }
    }

    private func categoryChip(title: String, icon: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption.weight(.medium))
                Text(title)
                    .font(.caption.weight(.medium))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(isSelected ? BrandTheme.accentDim : AppTheme.surface)
            .foregroundStyle(isSelected ? BrandTheme.accentText : AppTheme.secondaryText)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? BrandTheme.accentBorder : AppTheme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func presetRow(_ preset: PromptPreset) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: preset.resolvedIcon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(BrandTheme.accentText)
                .frame(width: 34, height: 34)
                .background(BrandTheme.accentDim)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(BrandTheme.accentBorder, lineWidth: 0.75)
                )
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(preset.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.primaryText)
                    if preset.isBuiltIn {
                        Text("Serie")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(AppTheme.surfaceRaised)
                            .foregroundStyle(AppTheme.secondaryText)
                            .clipShape(Capsule())
                    }
                    Spacer(minLength: 0)
                    Text(preset.category.displayName)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(AppTheme.secondaryText)
                }

                if let subtitle = preset.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(BrandTheme.accentText)
                }

                Text(preset.prompt)
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
                    .lineLimit(2)

                if !preset.metadataBadges.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(preset.metadataBadges, id: \.self) { badge in
                            Text(badge)
                                .font(.caption2.weight(.medium))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(AppTheme.surfaceRaised)
                                .foregroundStyle(AppTheme.secondaryText)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .strokeBorder(AppTheme.hairline, lineWidth: 0.75)
                                )
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct PromptPresetEditorView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var preset: PromptPreset?
    var initialCategory: PresetCategory = .general

    enum WebSearchPreferenceOption: String, CaseIterable, Identifiable {
        case unchanged = "unchanged"
        case enable = "enable"
        case disable = "disable"

        var id: String { rawValue }
        var label: String {
            switch self {
            case .unchanged: return "Sin cambios"
            case .enable: return "Activar al usar"
            case .disable: return "Desactivar al usar"
            }
        }
        var boolValue: Bool? {
            switch self {
            case .unchanged: return nil
            case .enable: return true
            case .disable: return false
            }
        }
        init(from value: Bool?) {
            switch value {
            case .none: self = .unchanged
            case .some(true): self = .enable
            case .some(false): self = .disable
            }
        }
    }

    @State private var name = ""
    @State private var icon = "sparkles"
    @State private var subtitle = ""
    @State private var category: PresetCategory = .general
    @State private var prompt = ""
    @State private var starterPrompt = ""
    @State private var useCustomTemperature = false
    @State private var temperature = 0.5
    @State private var webSearchOption: WebSearchPreferenceOption = .unchanged
    @State private var showPreview = false

    private let suggestedIcons = [
        "sparkles", "chevron.left.forwardslash.chevron.right", "pencil.and.outline",
        "globe", "list.bullet.rectangle.portrait", "checkmark.seal",
        "doc.text.magnifyingglass", "character.book.closed", "terminal",
        "brain.head.profile", "lightbulb", "bolt", "book", "magnifyingglass",
        "hammer", "chart.bar"
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Identidad") {
                    TextField("Nombre del preset", text: $name)
                    TextField("Descripción corta (opcional)", text: $subtitle)
                    Picker("Categoría", selection: $category) {
                        ForEach(PresetCategory.allCases) { item in
                            Label(item.displayName, systemImage: item.icon).tag(item)
                        }
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(suggestedIcons, id: \.self) { symbol in
                                Button {
                                    icon = symbol
                                } label: {
                                    Image(systemName: symbol)
                                        .font(.system(size: 16, weight: .medium))
                                        .frame(width: 38, height: 38)
                                        .background(icon == symbol ? BrandTheme.accentDim : AppTheme.surface)
                                        .foregroundStyle(icon == symbol ? BrandTheme.accentText : AppTheme.secondaryText)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(icon == symbol ? BrandTheme.accentBorder : AppTheme.hairline, lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    TextEditor(text: $prompt)
                        .frame(minHeight: 150)
                } header: {
                    Text("Instrucciones del sistema")
                } footer: {
                    Text("Se combina automáticamente con tu Personalidad, Estilo de escritura y Memoria local.")
                }

                Section {
                    TextField("Ej.: Revisa este código y dime qué mejorarías:", text: $starterPrompt, axis: .vertical)
                        .lineLimit(2...4)
                } header: {
                    Text("Plantilla inicial (opcional)")
                } footer: {
                    Text("Si la rellenas, al elegir este preset en un chat vacío se precargará en el campo de mensaje.")
                }

                Section("Comportamiento del modelo") {
                    Toggle("Fijar temperatura", isOn: $useCustomTemperature)
                    if useCustomTemperature {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Temperatura")
                                Spacer()
                                Text(temperature, format: .number.precision(.fractionLength(2)))
                                    .foregroundStyle(BrandTheme.accentText)
                                    .monospacedDigit()
                            }
                            Slider(value: $temperature, in: 0...1.5, step: 0.05)
                                .tint(BrandTheme.accent)
                            HStack(spacing: 8) {
                                quickTempButton("0.2 Preciso", value: 0.2)
                                quickTempButton("0.5 Equilibrado", value: 0.5)
                                quickTempButton("0.8 Creativo", value: 0.8)
                            }
                        }
                    }

                    Picker("Búsqueda web", selection: $webSearchOption) {
                        ForEach(WebSearchPreferenceOption.allCases) { option in
                            Text(option.label).tag(option)
                        }
                    }
                }

                Section {
                    DisclosureGroup("Vista previa del preset", isExpanded: $showPreview) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                Image(systemName: icon)
                                    .foregroundStyle(BrandTheme.accentText)
                                Text(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Sin nombre" : name)
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(category.displayName)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.secondaryText)
                            }
                            Text(prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Escribe las instrucciones del sistema…" : prompt)
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                            HStack(spacing: 8) {
                                Text(useCustomTemperature ? String(format: "Temp %.2f", temperature) : "Temp global")
                                Text("·")
                                Text("Web: \(webSearchOption.label)")
                            }
                            .font(.caption2)
                            .foregroundStyle(BrandTheme.accentText)
                        }
                        .padding(.vertical, 4)
                    }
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
                if let preset {
                    name = preset.name
                    icon = preset.resolvedIcon
                    subtitle = preset.subtitle ?? ""
                    category = preset.category
                    prompt = preset.prompt
                    starterPrompt = preset.starterPrompt ?? ""
                    if let temp = preset.temperature {
                        useCustomTemperature = true
                        temperature = temp
                    } else {
                        useCustomTemperature = false
                        temperature = 0.5
                    }
                    webSearchOption = WebSearchPreferenceOption(from: preset.webSearchPreferred)
                } else {
                    category = initialCategory
                    icon = initialCategory.icon
                }
            }
        }
    }

    private func quickTempButton(_ title: String, value: Double) -> some View {
        let selected = abs(temperature - value) < 0.01
        return Button {
            temperature = value
        } label: {
            Text(title)
                .font(.caption2.weight(.medium))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(selected ? BrandTheme.accentDim : AppTheme.surface)
                .foregroundStyle(selected ? BrandTheme.accentText : AppTheme.secondaryText)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(selected ? BrandTheme.accentBorder : AppTheme.hairline, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSub = subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedStarter = starterPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let tempValue: Double? = useCustomTemperature ? temperature : nil
        let webValue: Bool? = webSearchOption.boolValue

        if var existing = preset {
            existing.name = trimmedName
            existing.prompt = trimmedPrompt
            existing.icon = icon
            existing.subtitle = trimmedSub.isEmpty ? nil : trimmedSub
            existing.category = category
            existing.starterPrompt = trimmedStarter.isEmpty ? nil : starterPrompt
            existing.temperature = tempValue
            existing.webSearchPreferred = webValue
            settings.updatePromptPreset(existing)
        } else {
            settings.addPromptPreset(
                name: trimmedName,
                prompt: trimmedPrompt,
                icon: icon,
                subtitle: trimmedSub.isEmpty ? nil : trimmedSub,
                category: category,
                starterPrompt: trimmedStarter.isEmpty ? nil : starterPrompt,
                temperature: tempValue,
                webSearchPreferred: webValue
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
                    let badge = preset.metadataBadges.isEmpty ? "" : " · \(preset.metadataBadges.joined(separator: ", "))"
                    Label("\(preset.name)\(badge)", systemImage: preset.resolvedIcon)
                }
            }
        } label: {
            Label("Aplicar preset", systemImage: "text.badge.star")
        }
    }
}

/// Compact Helmcode pill displayed in the Chat top bar for 1-tap preset switching.
struct PresetSwitcherPill: View {
    @Bindable var conversation: Conversation
    @Environment(SettingsStore.self) private var settings

    let onSelectPreset: (PromptPreset?) -> Void
    let onManagePresets: () -> Void
    let onOpenWritingStyle: () -> Void

    private var activePreset: PromptPreset? {
        settings.activePreset(for: conversation)
    }

    var body: some View {
        Menu {
            Section("Presets activos") {
                Button {
                    onSelectPreset(nil)
                } label: {
                    if activePreset == nil {
                        Label("Sin preset (predeterminado)", systemImage: "checkmark")
                    } else {
                        Label("Sin preset (predeterminado)", systemImage: "circle.dashed")
                    }
                }

                ForEach(settings.allPromptPresets) { preset in
                    Button {
                        onSelectPreset(preset)
                    } label: {
                        let meta = preset.metadataBadges.isEmpty ? "" : " · \(preset.metadataBadges.prefix(2).joined(separator: " · "))"
                        if activePreset?.id == preset.id {
                            Label("\(preset.name)\(meta)", systemImage: "checkmark")
                        } else {
                            Label("\(preset.name)\(meta)", systemImage: preset.resolvedIcon)
                        }
                    }
                }
            }

            Divider()

            Button {
                onManagePresets()
            } label: {
                Label("Gestionar presets…", systemImage: "slider.horizontal.3")
            }

            Button {
                onOpenWritingStyle()
            } label: {
                let count = settings.writingStyle.activeRuleCount
                Label(
                    count > 0 ? "Personalidad y escritura (\(count))" : "Personalidad y escritura…",
                    systemImage: "pencil.and.outline"
                )
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: activePreset?.resolvedIcon ?? "text.badge.star")
                    .font(.caption.weight(.medium))
                Text(activePreset?.name ?? "Preset")
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(activePreset != nil ? BrandTheme.accentDim : AppTheme.surface)
            .foregroundStyle(activePreset != nil ? BrandTheme.accentText : AppTheme.secondaryText)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(activePreset != nil ? BrandTheme.accentBorder : AppTheme.hairline, lineWidth: 1)
            )
        }
        .accessibilityLabel("Cambiar preset de la conversación")
    }
}
