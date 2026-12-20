import SwiftData
import SwiftUI

struct ConversationListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SettingsStore.self) private var settings
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]
    @Query(sort: \ProjectFolder.createdAt, order: .forward) private var projects: [ProjectFolder]

    @Binding var selectedConversationID: UUID?
    @Binding var showSettings: Bool
    @Binding var showArena: Bool
    @Binding var showTemporaryChat: Bool

    @State private var searchText = ""
    @State private var selectedProjectID: UUID? = nil
    @State private var conversationToRename: Conversation?
    @State private var renameText = ""
    @State private var showNewChatSetup = false
    @State private var showNewProject = false
    @State private var projectToEdit: ProjectFolder?
    @State private var shareURL: URL?
    @State private var showHelp = false

    private var activeProject: ProjectFolder? {
        guard let selectedProjectID else { return nil }
        return projects.first(where: { $0.id == selectedProjectID })
    }

    var body: some View {
        conversationList
            .background(AppTheme.background)
            .navigationTitle(activeProject?.name ?? AppBranding.displayName)
            .searchable(text: $searchText, prompt: "Buscar conversaciones")
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Ajustes")

                    Button {
                        showHelp = true
                    } label: {
                        Image(systemName: "questionmark.circle")
                    }
                    .accessibilityLabel("Ayuda y privacidad")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showTemporaryChat = true
                    } label: {
                        Image(systemName: "eye.slash")
                    }
                    .accessibilityLabel("Chat temporal")

                    Button {
                        showArena = true
                    } label: {
                        Image(systemName: "square.split.2x1")
                    }
                    .accessibilityLabel("Modo Arena")

                    Button {
                        showNewChatSetup = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                    .accessibilityLabel("Nueva conversación")
                }
            }
            .alert("Renombrar conversación", isPresented: renameAlertPresented) {
                TextField("Título", text: $renameText)
                Button("Cancelar", role: .cancel) {
                    conversationToRename = nil
                }
                Button("Guardar") {
                    applyRename()
                }
            } message: {
                Text("Escribe un nombre corto para identificar este chat.")
            }
            .sheet(isPresented: $showNewChatSetup) {
                NewChatSetupView { providerID, modelID, prompt in
                    createConversation(
                        providerID: providerID,
                        modelID: modelID,
                        systemPrompt: prompt,
                        projectID: selectedProjectID
                    )
                }
            }
            .sheet(isPresented: $showNewProject) {
                ProjectEditorView(existing: nil) { created in
                    selectedProjectID = created.id
                }
            }
            .sheet(item: $projectToEdit) { folder in
                ProjectEditorView(existing: folder)
            }
            .sheet(isPresented: $showHelp) {
                NavigationStack {
                    HelpAndPrivacyView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Listo") { showHelp = false }
                            }
                        }
                }
            }
            .sheet(isPresented: sharePresented) {
                if let shareURL {
                    ShareLink(item: shareURL) {
                        Label("Compartir Markdown", systemImage: "square.and.arrow.up")
                    }
                    .padding()
                    .presentationDetents([.medium])
                }
            }
    }

    private var conversationList: some View {
        List(selection: $selectedConversationID) {
            Section {
                HStack(spacing: 10) {
                    quickActionButton(
                        title: "Modo Arena",
                        subtitle: "2 modelos",
                        icon: "square.split.2x1",
                        tint: AppTheme.accent
                    ) {
                        showArena = true
                    }
                    quickActionButton(
                        title: "Temporal",
                        subtitle: "Incógnito",
                        icon: "eye.slash",
                        tint: .orange
                    ) {
                        showTemporaryChat = true
                    }
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                .listRowBackground(Color.clear)
            }

            Section {
                if selectedProjectID != nil {
                    Button {
                        withAnimation { selectedProjectID = nil }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "tray.full")
                                .foregroundStyle(AppTheme.accent)
                                .frame(width: 24)
                            Text("Todos los chats")
                                .foregroundStyle(AppTheme.primaryText)
                            Spacer()
                            Text("\(conversations.count)")
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                    }
                    .listRowBackground(AppTheme.surface)
                }

                ForEach(projects, id: \.id) { project in
                    projectRow(project)
                }

                Button {
                    showNewProject = true
                } label: {
                    Label("Nuevo proyecto", systemImage: "folder.badge.plus")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppTheme.accent)
                }
                .listRowBackground(AppTheme.surface)
            } header: {
                Text("Proyectos")
            }

            if let project = activeProject {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: project.icon)
                            .foregroundStyle(Color(hex: project.colorHex))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(project.systemPrompt.isEmpty ? "Sin instrucciones fijas" : project.systemPrompt)
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                                .lineLimit(2)
                            if !project.referenceDocs.isEmpty {
                                Text("\(project.referenceDocs.count) archivo(s) de referencia")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(Color(hex: project.colorHex))
                            }
                        }
                        Spacer()
                        Button("Editar") {
                            projectToEdit = project
                        }
                        .font(.caption.weight(.semibold))
                    }
                    .listRowBackground(AppTheme.surface)

                    Button {
                        createQuickConversation(in: project)
                    } label: {
                        Label("Nuevo chat en \(project.name)", systemImage: "plus.bubble")
                            .foregroundStyle(Color(hex: project.colorHex))
                    }
                    .listRowBackground(AppTheme.surface)
                } header: {
                    Text("Contexto del proyecto")
                }
            }

            if !pinnedConversations.isEmpty {
                Section("Fijados") {
                    ForEach(pinnedConversations, id: \.id) { conversation in
                        conversationRow(conversation)
                    }
                }
            }

            Section(pinnedConversations.isEmpty ? "Conversaciones" : "Recientes") {
                if unpinnedConversations.isEmpty && pinnedConversations.isEmpty {
                    Text(searchText.isEmpty ? "Sin conversaciones aquí todavía." : "Sin resultados para «\(searchText)».")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.secondaryText)
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(unpinnedConversations, id: \.id) { conversation in
                        conversationRow(conversation)
                    }
                    .onDelete(perform: deleteUnpinnedOffsets)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
    }

    private func quickActionButton(title: String, subtitle: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.headline)
                    .foregroundStyle(tint)
                    .frame(width: 32, height: 32)
                    .background(tint.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.primaryText)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(AppTheme.hairline, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func projectRow(_ project: ProjectFolder) -> some View {
        let count = conversations.filter { $0.projectID == project.id }.count
        let isSelected = selectedProjectID == project.id
        Button {
            withAnimation {
                selectedProjectID = isSelected ? nil : project.id
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: project.icon)
                    .foregroundStyle(Color(hex: project.colorHex))
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(project.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.primaryText)
                    if !project.referenceDocs.isEmpty {
                        Text("\(project.referenceDocs.count) doc(s) fijos")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                }
                Spacer()
                Text("\(count)")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
                    .monospacedDigit()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color(hex: project.colorHex))
                }
            }
        }
        .listRowBackground(isSelected ? Color(hex: project.colorHex).opacity(0.10) : AppTheme.surface)
        .contextMenu {
            Button {
                createQuickConversation(in: project)
            } label: {
                Label("Nuevo chat en proyecto", systemImage: "plus.bubble")
            }
            Button {
                projectToEdit = project
            } label: {
                Label("Editar proyecto", systemImage: "pencil")
            }
            Button(role: .destructive) {
                deleteProject(project)
            } label: {
                Label("Eliminar proyecto", systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private func conversationRow(_ conversation: Conversation) -> some View {
        let project = projects.first(where: { $0.id == conversation.projectID })
        NavigationLink(value: conversation.id) {
            ConversationRow(conversation: conversation, settings: settings, project: project)
        }
        .listRowBackground(AppTheme.surface)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                delete(conversation)
            } label: {
                Label("Eliminar", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading) {
            Button {
                togglePin(conversation)
            } label: {
                Label(conversation.isPinned ? "Desfijar" : "Fijar", systemImage: conversation.isPinned ? "pin.slash" : "pin")
            }
            .tint(AppTheme.accent)
            Button {
                beginRename(conversation)
            } label: {
                Label("Renombrar", systemImage: "pencil")
            }
        }
        .contextMenu {
            Button {
                togglePin(conversation)
            } label: {
                Label(conversation.isPinned ? "Desfijar" : "Fijar", systemImage: conversation.isPinned ? "pin.slash" : "pin")
            }
            Button {
                beginRename(conversation)
            } label: {
                Label("Renombrar", systemImage: "pencil")
            }
            Menu {
                Button {
                    conversation.projectID = nil
                    conversation.touch()
                    try? modelContext.save()
                } label: {
                    if conversation.projectID == nil {
                        Label("Sin proyecto", systemImage: "checkmark")
                    } else {
                        Text("Sin proyecto")
                    }
                }
                ForEach(projects, id: \.id) { folder in
                    Button {
                        conversation.projectID = folder.id
                        conversation.touch()
                        try? modelContext.save()
                    } label: {
                        if conversation.projectID == folder.id {
                            Label(folder.name, systemImage: "checkmark")
                        } else {
                            Label(folder.name, systemImage: folder.icon)
                        }
                    }
                }
            } label: {
                Label("Mover a proyecto", systemImage: "folder")
            }
            Button {
                exportMarkdown(conversation)
            } label: {
                Label("Exportar Markdown", systemImage: "square.and.arrow.up")
            }
            Button(role: .destructive) {
                delete(conversation)
            } label: {
                Label("Eliminar", systemImage: "trash")
            }
        }
    }

    private var filteredConversations: [Conversation] {
        let byProject: [Conversation]
        if let selectedProjectID {
            byProject = conversations.filter { $0.projectID == selectedProjectID }
        } else {
            byProject = conversations
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return byProject }
        return byProject.filter { conversation in
            if conversation.title.localizedCaseInsensitiveContains(query) {
                return true
            }
            return conversation.messages.contains { message in
                message.content.localizedCaseInsensitiveContains(query)
                    || (message.reasoningContent?.localizedCaseInsensitiveContains(query) ?? false)
                    || message.documents.contains { $0.filename.localizedCaseInsensitiveContains(query) }
            }
        }
    }

    private var pinnedConversations: [Conversation] {
        filteredConversations.filter(\.isPinned)
    }

    private var unpinnedConversations: [Conversation] {
        filteredConversations.filter { !$0.isPinned }
    }

    private var renameAlertPresented: Binding<Bool> {
        Binding(
            get: { conversationToRename != nil },
            set: { if !$0 { conversationToRename = nil } }
        )
    }

    private var sharePresented: Binding<Bool> {
        Binding(
            get: { shareURL != nil },
            set: { if !$0 { shareURL = nil } }
        )
    }

    private func createConversation(providerID: ProviderID, modelID: String, systemPrompt: String?, projectID: UUID? = nil) {
        let conversation = Conversation(projectID: projectID)
        conversation.providerOverride = providerID.rawValue
        conversation.modelOverride = modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        if let systemPrompt, systemPrompt != settings.defaultSystemPrompt {
            conversation.systemPromptOverride = systemPrompt
        }
        modelContext.insert(conversation)
        try? modelContext.save()
        selectedConversationID = conversation.id
    }

    private func createQuickConversation(in project: ProjectFolder) {
        let conversation = Conversation(projectID: project.id)
        settings.applyDefaults(to: conversation)
        modelContext.insert(conversation)
        try? modelContext.save()
        selectedConversationID = conversation.id
    }

    private func deleteProject(_ project: ProjectFolder) {
        if selectedProjectID == project.id {
            selectedProjectID = nil
        }
        for conv in conversations where conv.projectID == project.id {
            conv.projectID = nil
        }
        modelContext.delete(project)
        try? modelContext.save()
    }

    private func beginRename(_ conversation: Conversation) {
        conversationToRename = conversation
        renameText = conversation.title
    }

    private func applyRename() {
        guard let conversation = conversationToRename else { return }
        let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            conversation.title = trimmed
            conversation.touch()
            try? modelContext.save()
        }
        conversationToRename = nil
    }

    private func togglePin(_ conversation: Conversation) {
        conversation.isPinned.toggle()
        conversation.touch()
        try? modelContext.save()
    }

    private func exportMarkdown(_ conversation: Conversation) {
        let profile = settings.resolvedProvider(for: conversation)
        let markdown = ConversationMarkdownExporter.export(
            title: conversation.title,
            providerName: profile.displayName,
            model: settings.resolvedModel(for: conversation),
            date: conversation.updatedAt,
            messages: conversation.orderedMessages.map { message in
                ExportMessage(
                    role: message.role,
                    content: message.content,
                    reasoning: message.reasoningContent,
                    documentNames: message.orderedDocuments.map(\.filename),
                    imageCount: message.attachments.count
                )
            }
        )
        let filename = conversation.title.replacingOccurrences(of: "/", with: "-") + ".md"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        if (try? markdown.write(to: url, atomically: true, encoding: .utf8)) != nil {
            shareURL = url
        }
    }

    private func delete(_ conversation: Conversation) {
        if selectedConversationID == conversation.id {
            selectedConversationID = nil
        }
        modelContext.delete(conversation)
        try? modelContext.save()
    }

    private func deleteUnpinnedOffsets(_ offsets: IndexSet) {
        for index in offsets {
            delete(unpinnedConversations[index])
        }
    }
}

private struct ConversationRow: View {
    let conversation: Conversation
    let settings: SettingsStore
    let project: ProjectFolder?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if conversation.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption)
                        .foregroundStyle(AppTheme.accent)
                }
                Text(conversation.title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.primaryText)
                    .lineLimit(1)
                if let project {
                    Spacer(minLength: 4)
                    HStack(spacing: 3) {
                        Image(systemName: project.icon)
                        Text(project.name)
                    }
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color(hex: project.colorHex).opacity(0.14))
                    .foregroundStyle(Color(hex: project.colorHex))
                    .clipShape(Capsule())
                    .lineLimit(1)
                }
            }
            Text(conversation.previewText)
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondaryText)
                .lineLimit(2)
            HStack(spacing: 6) {
                if conversation.providerOverride != nil {
                    Text(settings.resolvedProvider(for: conversation).displayName)
                }
                if let model = conversation.modelOverride, !model.isEmpty {
                    Text("·")
                    Text(model)
                        .lineLimit(1)
                }
                Spacer()
                Text(conversation.updatedAt, format: .relative(presentation: .named))
            }
            .font(.caption)
            .foregroundStyle(AppTheme.secondaryText)
        }
        .padding(.vertical, 4)
    }
}
