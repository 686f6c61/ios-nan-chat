import SwiftUI

struct ModelVisibilityView: View {
    @Environment(SettingsStore.self) private var settings

    let provider: ProviderID

    enum FilterMode: String, CaseIterable, Identifiable {
        case all = "Todos"
        case visible = "Visibles"
        case hidden = "Ocultos"
        var id: String { rawValue }
    }

    @State private var searchText = ""
    @State private var filterMode: FilterMode = .all

    private var profile: ProviderProfile {
        settings.profile(for: provider)
    }

    private var currentModel: String {
        settings.defaultModel(for: provider)
    }

    private var allModels: [String] {
        settings.availableModels(for: provider)
    }

    private var visibleCount: Int {
        allModels.filter { !settings.isModelHidden($0, for: provider) || $0 == currentModel }.count
    }

    private var filteredModels: [String] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return allModels.filter { id in
            let isHidden = settings.isModelHidden(id, for: provider) && id != currentModel
            switch filterMode {
            case .all:
                break
            case .visible:
                if isHidden { return false }
            case .hidden:
                if !isHidden { return false }
            }
            if !query.isEmpty {
                return id.localizedCaseInsensitiveContains(query)
            }
            return true
        }
    }

    private var isFetchingThisProvider: Bool {
        settings.isFetchingModels && settings.fetchingProviderID == provider
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("\(visibleCount) visibles de \(allModels.count)", systemImage: "eye")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.primaryText)
                        Spacer()
                        if isFetchingThisProvider {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }

                    Picker("Filtro", selection: $filterMode) {
                        ForEach(FilterMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)

                HStack(spacing: 10) {
                    Button {
                        settings.showAllModels(for: provider)
                    } label: {
                        Label("Mostrar todos", systemImage: "eye")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.accent)

                    Button {
                        settings.hideAllModels(allModels, except: currentModel, for: provider)
                    } label: {
                        Label("Solo el actual", systemImage: "eye.slash")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.secondary)
                }

                if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !filteredModels.isEmpty {
                    HStack(spacing: 10) {
                        Button {
                            for model in filteredModels {
                                settings.setModelHidden(model, hidden: false, for: provider)
                            }
                        } label: {
                            Text("Mostrar filtrados (\(filteredModels.count))")
                                .font(.caption.weight(.medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)

                        Button {
                            settings.hideAllModels(filteredModels, except: currentModel, for: provider)
                        } label: {
                            Text("Ocultar filtrados")
                                .font(.caption.weight(.medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            } footer: {
                Text("Los modelos ocultos desaparecen de los selectores del chat, Ajustes y Modo Arena. El modelo activo siempre permanece visible.")
            }

            Section("Modelos de \(profile.displayName)") {
                if filteredModels.isEmpty {
                    ContentUnavailableView(
                        "Sin modelos",
                        systemImage: "line.3.horizontal.decrease.circle",
                        description: Text("No hay modelos que coincidan con el filtro actual.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(filteredModels, id: \.self) { model in
                        let isCurrent = model == currentModel
                        let isVisible = !settings.isModelHidden(model, for: provider) || isCurrent
                        Toggle(isOn: Binding(
                            get: { isVisible },
                            set: { show in
                                guard !isCurrent else { return }
                                settings.setModelHidden(model, hidden: !show, for: provider)
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(model)
                                        .font(.subheadline)
                                        .foregroundStyle(isVisible ? AppTheme.primaryText : AppTheme.secondaryText)
                                        .lineLimit(2)
                                    if isCurrent {
                                        Text("Actual")
                                            .font(.caption2.weight(.semibold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(AppTheme.accent.opacity(0.14))
                                            .foregroundStyle(AppTheme.accent)
                                            .clipShape(Capsule())
                                    }
                                }
                                if model.localizedCaseInsensitiveContains("abliterated") {
                                    Text("abliterated")
                                        .font(.caption2)
                                        .foregroundStyle(AppTheme.secondaryText)
                                }
                            }
                        }
                        .disabled(isCurrent)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle("Gestionar modelos")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Buscar entre \(allModels.count) modelos")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await settings.fetchModels(for: provider) }
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                }
                .disabled(isFetchingThisProvider)
                .accessibilityLabel("Actualizar lista de modelos")
            }
        }
    }
}
