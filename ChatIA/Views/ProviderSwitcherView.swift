import SwiftData
import SwiftUI

struct ProviderSwitcherView: View {
    @Bindable var conversation: Conversation
    @Environment(SettingsStore.self) private var settings
    @Environment(\.modelContext) private var modelContext
    @State private var showManageModels = false

    var body: some View {
        Menu {
            Section("Proveedor") {
                ForEach(settings.allProfiles) { profile in
                    Button {
                        selectProvider(profile.id)
                    } label: {
                        if currentProvider.id == profile.id {
                            Label(profile.displayName, systemImage: "checkmark")
                        } else {
                            Text(profile.displayName)
                        }
                    }
                }
            }

            Section("Modelo") {
                ForEach(modelChoices, id: \.self) { model in
                    Button {
                        conversation.modelOverride = model
                        conversation.touch()
                        try? modelContext.save()
                    } label: {
                        if currentModel == model {
                            Label(model, systemImage: "checkmark")
                        } else {
                            Text(model)
                        }
                    }
                }

                Divider()

                Button {
                    showManageModels = true
                } label: {
                    Label("Gestionar modelos…", systemImage: "slider.horizontal.3")
                }
            }
        } label: {
            VStack(spacing: 1) {
                Text(currentProvider.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryText)
                Text(currentModel)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(AppTheme.surface)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(AppTheme.hairline, lineWidth: 1)
            )
        }
        .accessibilityLabel("Cambiar proveedor y modelo")
        .sheet(isPresented: $showManageModels) {
            NavigationStack {
                ModelVisibilityView(provider: currentProvider.id)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Listo") { showManageModels = false }
                        }
                    }
            }
        }
    }

    private var currentProvider: ProviderProfile {
        settings.resolvedProvider(for: conversation)
    }

    private var currentModel: String {
        settings.resolvedModel(for: conversation)
    }

    private var modelChoices: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for id in settings.visibleModels(for: currentProvider.id, alwaysInclude: currentModel) {
            if seen.insert(id).inserted {
                result.append(id)
            }
        }
        return result
    }

    private func selectProvider(_ id: ProviderID) {
        conversation.providerOverride = id.rawValue
        conversation.modelOverride = settings.defaultModel(for: id)
        conversation.touch()
        try? modelContext.save()
    }
}
