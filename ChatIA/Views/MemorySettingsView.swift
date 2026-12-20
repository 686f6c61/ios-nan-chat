import SwiftData
import SwiftUI

enum MemoryCategory: String, CaseIterable, Identifiable {
    case perfil = "Perfil"
    case preferencia = "Preferencia"
    case trabajo = "Trabajo"
    case proyecto = "Proyecto"
    case general = "General"

    var id: String { rawValue }
}

struct MemorySettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SettingsStore.self) private var settings
    @Query(sort: \MemoryItem.createdAt, order: .reverse) private var memories: [MemoryItem]

    @State private var showAddSheet = false
    @State private var editingItem: MemoryItem?

    var body: some View {
        @Bindable var settings = settings

        List {
            Section {
                Toggle(isOn: $settings.memoryEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Usar memoria en nuevos chats")
                        Text("Inyecta los recuerdos activos en el prompt del sistema automáticamente.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                }
            } footer: {
                Text("Los chats temporales (incógnito) no utilizan la memoria salvo que la actives manualmente.")
            }

            Section {
                if memories.isEmpty {
                    ContentUnavailableView(
                        "Sin recuerdos guardados",
                        systemImage: "brain.head.profile",
                        description: Text("Añade preferencias, datos personales o contexto habitual para no repetirlo en cada conversación.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(memories, id: \.id) { item in
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(item.category)
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .background(AppTheme.accent.opacity(0.14))
                                        .foregroundStyle(AppTheme.accent)
                                        .clipShape(Capsule())
                                    Spacer()
                                }
                                Text(item.content)
                                    .font(.subheadline)
                                    .foregroundStyle(item.isEnabled ? AppTheme.primaryText : AppTheme.secondaryText)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                editingItem = item
                            }

                            Toggle("", isOn: Binding(
                                get: { item.isEnabled },
                                set: { newValue in
                                    item.isEnabled = newValue
                                    try? modelContext.save()
                                }
                            ))
                            .labelsHidden()
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete(perform: deleteOffsets)
                }
            } header: {
                Text("Recuerdos guardados (\(memories.filter(\.isEnabled).count)/\(memories.count))")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle("Memoria local")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddSheet = true
                } label: {
                    Label("Añadir recuerdo", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            MemoryItemEditorSheet(existing: nil, initialText: "")
        }
        .sheet(item: $editingItem) { item in
            MemoryItemEditorSheet(existing: item, initialText: item.content)
        }
    }

    private func deleteOffsets(_ offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(memories[index])
        }
        try? modelContext.save()
    }
}

struct MemoryItemEditorSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let existing: MemoryItem?
    let initialText: String
    var onSaved: (() -> Void)?

    @State private var content: String = ""
    @State private var category: String = MemoryCategory.general.rawValue
    @State private var isEnabled: Bool = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Categoría") {
                    Picker("Categoría", selection: $category) {
                        ForEach(MemoryCategory.allCases) { cat in
                            Text(cat.rawValue).tag(cat.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    TextEditor(text: $content)
                        .frame(minHeight: 110)
                } header: {
                    Text("Hecho o preferencia")
                } footer: {
                    Text("Ejemplo: «Soy desarrollador iOS y prefiero ejemplos en SwiftUI concisos y en español.»")
                }

                Section {
                    Toggle("Activo en conversaciones", isOn: $isEnabled)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle(existing == nil ? "Guardar en memoria" : "Editar recuerdo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { save() }
                        .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let existing {
                    content = existing.content
                    category = existing.category
                    isEnabled = existing.isEnabled
                } else {
                    content = initialText.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }
    }

    private func save() {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let existing {
            existing.content = trimmed
            existing.category = category
            existing.isEnabled = isEnabled
        } else {
            let item = MemoryItem(content: trimmed, category: category, isEnabled: isEnabled)
            modelContext.insert(item)
        }
        try? modelContext.save()
        onSaved?()
        dismiss()
    }
}
