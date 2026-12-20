import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ProjectEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let existing: ProjectFolder?
    var onSaved: ((ProjectFolder) -> Void)?

    @State private var name: String = ""
    @State private var icon: String = "folder.fill"
    @State private var colorHex: String = "#007AFF"
    @State private var systemPrompt: String = ""
    @State private var referenceDocs: [ProjectReferenceDocument] = []
    @State private var showFileImporter = false
    @State private var errorMessage: String?

    private let availableIcons = [
        "folder.fill", "laptopcomputer", "server.rack", "book.fill",
        "sparkles", "briefcase.fill", "hammer.fill", "globe",
        "doc.text.fill", "brain.head.profile", "terminal.fill", "star.fill"
    ]

    private let availableColors: [(name: String, hex: String)] = [
        ("Azul", "#007AFF"),
        ("Índigo", "#5856D6"),
        ("Morado", "#AF52DE"),
        ("Rosa", "#FF2D55"),
        ("Naranja", "#FF9500"),
        ("Verde", "#34C759"),
        ("Turquesa", "#00C7BE"),
        ("Gris", "#8E8E93")
    ]

    init(existing: ProjectFolder? = nil, onSaved: ((ProjectFolder) -> Void)? = nil) {
        self.existing = existing
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Proyecto") {
                    TextField("Nombre del proyecto", text: $name)
                        .textInputAutocapitalization(.sentences)
                }

                Section("Icono y color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(availableIcons, id: \.self) { symbol in
                            Button {
                                icon = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.title3)
                                    .frame(width: 40, height: 40)
                                    .background(icon == symbol ? Color(hex: colorHex).opacity(0.18) : AppTheme.surface)
                                    .foregroundStyle(icon == symbol ? Color(hex: colorHex) : AppTheme.primaryText)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(icon == symbol ? Color(hex: colorHex) : Color.clear, lineWidth: 1.5)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)

                    HStack(spacing: 12) {
                        ForEach(availableColors, id: \.hex) { item in
                            Button {
                                colorHex = item.hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: item.hex))
                                    .frame(width: 26, height: 26)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.white, lineWidth: colorHex == item.hex ? 2.5 : 0)
                                            .padding(2)
                                    )
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color(hex: item.hex), lineWidth: colorHex == item.hex ? 1.5 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(item.name)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }

                Section {
                    TextEditor(text: $systemPrompt)
                        .frame(minHeight: 110)
                } header: {
                    Text("Instrucciones fijas del proyecto")
                } footer: {
                    Text("Se inyectan automáticamente en el contexto del sistema de cada chat dentro de este proyecto.")
                }

                Section {
                    if referenceDocs.isEmpty {
                        Text("Sin documentos de referencia.")
                            .foregroundStyle(AppTheme.secondaryText)
                    } else {
                        ForEach(referenceDocs) { doc in
                            HStack(spacing: 10) {
                                Image(systemName: "doc.text.fill")
                                    .foregroundStyle(Color(hex: colorHex))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(doc.filename)
                                        .font(.subheadline.weight(.medium))
                                        .lineLimit(1)
                                    Text("\(TokenFormatter.number(doc.characterCount)) caracteres" + (doc.wasTruncated ? " · Recortado" : ""))
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.secondaryText)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    referenceDocs.removeAll { $0.id == doc.id }
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Button {
                        showFileImporter = true
                    } label: {
                        Label("Adjuntar archivo de referencia", systemImage: "doc.badge.plus")
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text("Archivos de referencia permanentes")
                } footer: {
                    Text("PDF, TXT, Markdown, JSON o código fuente. Su contenido se añade al contexto en todos los chats del proyecto.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle(existing == nil ? "Nuevo proyecto" : "Editar proyecto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: DocumentAttachmentService.supportedTypes,
                allowsMultipleSelection: true
            ) { result in
                errorMessage = nil
                switch result {
                case .success(let urls):
                    for url in urls {
                        do {
                            let extracted = try DocumentAttachmentService.extract(from: url)
                            referenceDocs.append(ProjectReferenceDocument(from: extracted))
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
            .onAppear {
                if let existing {
                    name = existing.name
                    icon = existing.icon
                    colorHex = existing.colorHex
                    systemPrompt = existing.systemPrompt
                    referenceDocs = existing.referenceDocs
                }
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        let target: ProjectFolder
        if let existing {
            existing.name = trimmedName
            existing.icon = icon
            existing.colorHex = colorHex
            existing.systemPrompt = systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.referenceDocs = referenceDocs
            target = existing
        } else {
            let folder = ProjectFolder(
                name: trimmedName,
                icon: icon,
                colorHex: colorHex,
                systemPrompt: systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            folder.referenceDocs = referenceDocs
            modelContext.insert(folder)
            target = folder
        }
        try? modelContext.save()
        onSaved?(target)
        dismiss()
    }
}
