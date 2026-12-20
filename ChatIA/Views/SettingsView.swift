import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SettingsStore.self) private var settings
    @Environment(\.dismiss) private var dismiss

    @State private var showNewProvider = false
    @State private var editingProvider: StoredCustomProvider?
    @State private var extraModelDrafts: [String: String] = [:]
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var showBackupExporter = false
    @State private var showBackupImporter = false
    @State private var backupDocument: BackupDocument?
    @State private var backupFilename = BackupService.defaultFilename()
    @State private var backupAlertTitle = ""
    @State private var backupAlertMessage = ""
    @State private var showBackupAlert = false

    var body: some View {
        @Bindable var settings = settings

        NavigationStack {
            Form {
                Section {
                    Picker("Proveedor", selection: $settings.selectedProviderID) {
                        ForEach(settings.allProfiles) { profile in
                            Text(profile.displayName).tag(profile.id)
                        }
                    }
                } header: {
                    Text("Proveedor activo")
                } footer: {
                    Text("Los chats nuevos usarán este proveedor. Cada conversación puede cambiarlo después desde la cabecera.")
                }

                ForEach(ProviderCatalog.builtIn) { profile in
                    builtInSection(profile, settings: settings)
                }

                Section {
                    if settings.customProviders.isEmpty {
                        Text("Todavía no hay proveedores libres.")
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                    ForEach(settings.customProviders, id: \.id) { stored in
                        customProviderRow(stored, settings: settings)
                    }
                    Button {
                        showNewProvider = true
                    } label: {
                        Label("Añadir proveedor", systemImage: "plus")
                    }
                } header: {
                    Text("Proveedores y modelos libres")
                } footer: {
                    Text("Crea tantos proveedores como necesites: OpenRouter, Ollama, LM Studio, vLLM, Groq, xAI u otros. Cada uno guarda su propia clave en el Llavero.")
                }

                Section {
                    PromptPresetPicker(presets: settings.allPromptPresets) { preset in
                        settings.defaultSystemPrompt = preset.prompt
                    }
                    TextEditor(text: $settings.defaultSystemPrompt)
                        .frame(minHeight: 120)
                    NavigationLink {
                        PromptPresetsView()
                    } label: {
                        HStack {
                            Text("Gestionar presets")
                            Spacer()
                            Text("\(settings.promptPresets.count)")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AppTheme.secondaryText)
                                .monospacedDigit()
                        }
                    }
                } header: {
                    Text("Prompt del sistema")
                } footer: {
                    Text("Se envía al inicio de cada conversación, salvo que el chat tenga un valor propio.")
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Temperatura")
                            Spacer()
                            Text(settings.defaultTemperature, format: .number.precision(.fractionLength(2)))
                                .foregroundStyle(AppTheme.secondaryText)
                                .monospacedDigit()
                        }
                        Slider(value: $settings.defaultTemperature, in: 0...2, step: 0.05)
                    }
                    Toggle(isOn: $settings.defaultA2UIEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Modo A2UI v1.0 por defecto")
                            Text("Permite al modelo responder con tarjetas, formularios y botones nativos de SwiftUI.")
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                    }
                } header: {
                    Text("Generación")
                } footer: {
                    Text("Valores bajos producen respuestas más precisas; valores altos, más creativas. Algunos modelos de razonamiento ignoran este parámetro.")
                }

                Section {
                    Toggle(isOn: $settings.webSearchEnabledByDefault) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Activar búsqueda web por defecto")
                            Text("Permite al modelo buscar en Internet y leer enlaces directamente desde el iPhone.")
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                    }

                    Picker("Motor de búsqueda", selection: $settings.webSearchEngine) {
                        ForEach(WebSearchEngine.allCases) { engine in
                            Text(engine.displayName).tag(engine)
                        }
                    }

                    Stepper("Máximo de fuentes: \(settings.webSearchMaxResults)", value: $settings.webSearchMaxResults, in: 3...20)

                    if settings.webSearchEngine == .tavily {
                        SecureField("API key de Tavily (tvly-...)", text: $settings.tavilyAPIKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if let fp = SecurityGuard.maskedFingerprint(for: settings.tavilyAPIKey) {
                            Label(fp, systemImage: "lock.fill")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                        Text("Capa gratuita de 1.000 búsquedas/mes en tavily.com. Si se deja vacía, se usará DuckDuckGo automáticamente.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    } else if settings.webSearchEngine == .brave {
                        SecureField("API key de Brave Search", text: $settings.braveAPIKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if let fp = SecurityGuard.maskedFingerprint(for: settings.braveAPIKey) {
                            Label(fp, systemImage: "lock.fill")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                        Text("Clave de Brave Search API (api.search.brave.com). Si se deja vacía, se usará DuckDuckGo automáticamente.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                } header: {
                    Text("Búsqueda web")
                } footer: {
                    Text("DuckDuckGo funciona sin claves ni servidores externos. También puedes activar o desactivar la pastilla Web en cada conversación.")
                }

                Section {
                    NavigationLink {
                        TokenUsageAdminView()
                    } label: {
                        Label("Panel de consumo de tokens", systemImage: "chart.bar.xaxis")
                    }
                } header: {
                    Text("Consumo de tokens")
                } footer: {
                    Text("Consulta los tokens consumidos filtrados por mes, proveedor y modelo.")
                }

                Section {
                    Toggle(isOn: $settings.memoryEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Usar memoria en nuevos chats")
                            Text("Inyecta tus recuerdos locales en el prompt del sistema.")
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                    }
                    NavigationLink {
                        MemorySettingsView()
                    } label: {
                        Label("Gestionar recuerdos", systemImage: "brain.head.profile")
                    }
                } header: {
                    Text("Memoria")
                }

                Section {
                    Toggle(isOn: Binding(
                        get: { settings.faceIDLockEnabled },
                        set: { newValue in
                            if newValue {
                                Task { @MainActor in
                                    let ok = await BiometricAuthService.authenticate(
                                        reason: "Activa el bloqueo con \(BiometricAuthService.biometryDisplayName) en NaN Chat."
                                    )
                                    if ok {
                                        settings.faceIDLockEnabled = true
                                    }
                                }
                            } else {
                                settings.faceIDLockEnabled = false
                            }
                        }
                    )) {
                        Label("Bloquear con \(BiometricAuthService.biometryDisplayName)", systemImage: BiometricAuthService.biometrySymbolName)
                    }

                    Toggle(isOn: $settings.appSwitcherPrivacyEnabled) {
                        Label("Ocultar pantalla en selector de apps", systemImage: "eye.trianglebadge.exclamationmark")
                    }

                    NavigationLink {
                        HelpAndPrivacyView()
                    } label: {
                        Label("Ayuda y privacidad", systemImage: "questionmark.circle")
                    }
                } header: {
                    Text("Privacidad y seguridad")
                } footer: {
                    Text("Protege tus conversaciones al abrir la app o volver desde segundo plano. También puedes usar Chat temporal para conversaciones que no se guardan.")
                }


                Section {
                    Picker("Tema", selection: $settings.appearanceMode) {
                        ForEach(AppAppearanceMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }

                    Picker("Tamaño de letra", selection: $settings.chatFontScale) {
                        ForEach(ChatFontScale.allCases) { scale in
                            Text(scale.displayName).tag(scale)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Vista previa")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                        Text("Así se verán los mensajes del chat con este tamaño de letra.")
                            .font(settings.chatFontScale.bodyFont)
                            .foregroundStyle(AppTheme.primaryText)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Apariencia")
                } footer: {
                    Text("«OLED negro puro» usa negro absoluto (#000000) para ahorrar batería en pantallas OLED.")
                }

                Section {
                    NavigationLink {
                        WritingStyleSettingsView()
                    } label: {
                        HStack {
                            Label("Personalidad y estilo de escritura", systemImage: "pencil.and.outline")
                            Spacer()
                            let activeCount = settings.writingStyle.activeRuleCount
                            if activeCount > 0 {
                                Text(activeCount == 1 ? "1 activa" : "\(activeCount) activas")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(BrandTheme.accentText)
                            }
                        }
                    }
                } header: {
                    Text("Personalidad y escritura")
                } footer: {
                    Text("Configura la personalidad del modelo y reglas como no usar rayas largas (—), ir al grano o evitar relleno.")
                }

                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Pausa de silencio para enviar")
                            Spacer()
                            Text("\(settings.voiceSilenceDelay, format: .number.precision(.fractionLength(1))) s")
                                .foregroundStyle(AppTheme.secondaryText)
                                .monospacedDigit()
                        }
                        Slider(value: $settings.voiceSilenceDelay, in: 1.0...3.0, step: 0.1)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Velocidad de voz")
                            Spacer()
                            Text("\(settings.voiceSpeechRate, format: .number.precision(.fractionLength(2)))")
                                .foregroundStyle(AppTheme.secondaryText)
                                .monospacedDigit()
                        }
                        Slider(value: $settings.voiceSpeechRate, in: 0.40...0.60, step: 0.02)
                    }

                    Toggle("Escucha continua por defecto", isOn: $settings.voiceAutoListen)
                } header: {
                    Text("Voz")
                } footer: {
                    Text("100 % nativo iOS sin claves. Al terminar de hablar el asistente, vuelve a escucharte automáticamente si la escucha continua está activa.")
                }

                Section {
                    Toggle("Avisar al terminar respuesta", isOn: Binding(
                        get: { settings.notifyOnCompletion },
                        set: { enabled in
                            if enabled {
                                Task { @MainActor in
                                    let granted = await NotificationService.requestAuthorization()
                                    notificationStatus = await NotificationService.authorizationStatus()
                                    settings.notifyOnCompletion = granted
                                }
                            } else {
                                settings.notifyOnCompletion = false
                            }
                        }
                    ))

                    if notificationStatus == .denied {
                        Text("Las notificaciones están desactivadas en Ajustes de iOS para NaN Chat.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                    if settings.notifyOnCompletion {
                        Toggle("Solo en segundo plano", isOn: $settings.notifyOnlyInBackground)
                        Toggle("Sonido", isOn: $settings.notifySoundEnabled)
                    }
                } header: {
                    Text("Notificaciones")
                } footer: {
                    Text("Recibe un aviso local cuando termine una respuesta larga con razonamiento o búsqueda web.")
                }

                Section {
                    Button {
                        do {
                            let backup = BackupService.exportBackup(context: modelContext, settings: settings)
                            let data = try BackupService.encode(backup)
                            backupDocument = BackupDocument(data: data)
                            backupFilename = BackupService.defaultFilename()
                            showBackupExporter = true
                        } catch {
                            backupAlertTitle = "Error al exportar"
                            backupAlertMessage = error.localizedDescription
                            showBackupAlert = true
                        }
                    } label: {
                        Label("Exportar copia (JSON)", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        showBackupImporter = true
                    } label: {
                        Label("Importar copia (JSON)", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Copia de seguridad")
                } footer: {
                    Text("Exporta o restaura tus chats, proyectos, recuerdos, presets y preferencias en JSON. Nunca incluye claves API.")
                }

                Section {
                    LabeledContent("Aplicación", value: AppBranding.displayName)
                    LabeledContent("Marca", value: AppBranding.studioName)
                    LabeledContent("Autor") {
                        Link(AppBranding.authorHandle, destination: AppBranding.authorURL)
                    }
                    LabeledContent("Versión", value: appVersionLabel)
                    LabeledContent("Atajos y Botón Acción", value: "Disponible en app Atajos")
                    LabeledContent("Compatibilidad", value: "iOS 17+")
                } header: {
                    Text("Acerca de")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
            .sheet(isPresented: $showNewProvider) {
                CustomProviderEditorView(existing: nil)
            }
            .sheet(item: $editingProvider) { stored in
                CustomProviderEditorView(existing: stored)
            }
            .fileExporter(
                isPresented: $showBackupExporter,
                document: backupDocument,
                contentType: .json,
                defaultFilename: backupFilename
            ) { result in
                if case .failure(let error) = result {
                    backupAlertTitle = "Error al exportar"
                    backupAlertMessage = error.localizedDescription
                    showBackupAlert = true
                }
            }
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.json]
            ) { result in
                switch result {
                case .success(let url):
                    let accessing = url.startAccessingSecurityScopedResource()
                    defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        let backup = try BackupService.decode(data)
                        let summary = try BackupService.importBackup(backup, into: modelContext, settings: settings)
                        backupAlertTitle = "Copia restaurada"
                        backupAlertMessage = summary.descriptionText
                        showBackupAlert = true
                    } catch {
                        backupAlertTitle = "Error al importar"
                        backupAlertMessage = "No se pudo leer la copia de seguridad: \(error.localizedDescription)"
                        showBackupAlert = true
                    }
                case .failure(let error):
                    backupAlertTitle = "Error al importar"
                    backupAlertMessage = error.localizedDescription
                    showBackupAlert = true
                }
            }
            .alert(backupAlertTitle, isPresented: $showBackupAlert) {
                Button("Aceptar", role: .cancel) {}
            } message: {
                Text(backupAlertMessage)
            }
            .task {
                notificationStatus = await NotificationService.authorizationStatus()
            }
        }
    }

    @ViewBuilder
    private func apiKeyStatusBadge(isConfigured: Bool) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(isConfigured ? Color.green : AppTheme.secondaryText.opacity(0.6))
                .frame(width: 6, height: 6)
            Text(isConfigured ? "Configurada" : "Sin clave")
                .font(.caption2.weight(.semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(isConfigured ? Color.green.opacity(0.14) : AppTheme.surface)
        .foregroundStyle(isConfigured ? Color.green : AppTheme.secondaryText)
        .clipShape(Capsule())
    }

    @ViewBuilder
    private func builtInSection(_ profile: ProviderProfile, settings: SettingsStore) -> some View {
        Section {
            LabeledContent("URL base", value: profile.defaultBaseURL)
            LabeledContent("Formato", value: profile.format.displayName)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("API Key")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.secondaryText)
                    Spacer()
                    apiKeyStatusBadge(isConfigured: !settings.apiKey(for: profile.id).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                SecureField(profile.apiKeyPlaceholder, text: apiKeyBinding(settings, provider: profile.id))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            if let fp = SecurityGuard.maskedFingerprint(for: settings.apiKey(for: profile.id)) {
                Label(fp, systemImage: "lock.fill")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
            }

            ModelSelectionView(
                modelID: defaultModelBinding(settings, provider: profile.id),
                presetModels: settings.visibleModels(for: profile.id),
                fetchedModels: [],
                isFetching: settings.isFetchingModels && settings.fetchingProviderID == profile.id,
                fetchError: settings.fetchingProviderID == profile.id || settings.fetchingProviderID == nil ? settings.modelsFetchError : nil,
                onFetch: {
                    Task { await settings.fetchModels(for: profile.id) }
                }
            )

            NavigationLink {
                ModelVisibilityView(provider: profile.id)
            } label: {
                HStack {
                    Label("Gestionar modelos", systemImage: "slider.horizontal.3")
                    Spacer()
                    let total = settings.availableModels(for: profile.id).count
                    let visible = settings.visibleModels(for: profile.id).count
                    Text("\(visible)/\(total)")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                        .monospacedDigit()
                }
            }

            extraModelsEditor(for: profile.id, settings: settings)
        } header: {
            Text(profile.displayName)
        } footer: {
            Text(footer(for: profile))
        }
    }

    @ViewBuilder
    private func customProviderRow(_ stored: StoredCustomProvider, settings: SettingsStore) -> some View {
        let profile = stored.asProfile()
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.displayName)
                        .font(.headline)
                    Text(profile.defaultBaseURL)
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                    Text(profile.format.displayName)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                }
                Spacer()
                Button("Editar") {
                    editingProvider = stored
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("API Key")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.secondaryText)
                    Spacer()
                    apiKeyStatusBadge(isConfigured: !settings.apiKey(for: profile.id).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                SecureField(profile.apiKeyPlaceholder, text: apiKeyBinding(settings, provider: profile.id))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            if let fp = SecurityGuard.maskedFingerprint(for: settings.apiKey(for: profile.id)) {
                Label(fp, systemImage: "lock.fill")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
            }

            ModelSelectionView(
                modelID: defaultModelBinding(settings, provider: profile.id),
                presetModels: settings.visibleModels(for: profile.id),
                fetchedModels: [],
                isFetching: settings.isFetchingModels && settings.fetchingProviderID == profile.id,
                fetchError: settings.fetchingProviderID == profile.id ? settings.modelsFetchError : nil,
                onFetch: {
                    Task { await settings.fetchModels(for: profile.id) }
                }
            )

            NavigationLink {
                ModelVisibilityView(provider: profile.id)
            } label: {
                HStack {
                    Label("Gestionar modelos", systemImage: "slider.horizontal.3")
                        .font(.subheadline)
                    Spacer()
                    let total = settings.availableModels(for: profile.id).count
                    let visible = settings.visibleModels(for: profile.id).count
                    Text("\(visible)/\(total)")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                        .monospacedDigit()
                }
            }

            Button(role: .destructive) {
                settings.deleteCustomProvider(profile.id)
            } label: {
                Label("Eliminar proveedor", systemImage: "trash")
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private func extraModelsEditor(for provider: ProviderID, settings: SettingsStore) -> some View {
        let extras = settings.extraModels(for: provider)
        if !extras.isEmpty {
            ForEach(extras, id: \.self) { model in
                HStack {
                    Text(model)
                        .font(.footnote)
                    Spacer()
                    Button(role: .destructive) {
                        settings.removeExtraModel(model, for: provider)
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        HStack {
            TextField("Añadir modelo personalizado", text: extraDraftBinding(for: provider))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Añadir") {
                settings.addExtraModel(extraModelDrafts[provider.rawValue] ?? "", for: provider)
                extraModelDrafts[provider.rawValue] = ""
            }
            .disabled((extraModelDrafts[provider.rawValue] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func footer(for profile: ProviderProfile) -> String {
        switch profile.id {
        case .nanBuilders:
            return "Pega la clave de NaN Builders (empieza por sk-...). Se guarda solo en el Llavero de iOS."
        case .openAI:
            return "Pega la clave de OpenAI. La URL base ya es https://api.openai.com/v1 y el modelo inicial es gpt-6.2-sol."
        case .anthropic:
            return "Pega la clave de Anthropic (empieza por sk-ant-...). Esta app usa la API nativa de Messages, no el formato de OpenAI."
        default:
            return "La clave se guarda solo en el Llavero de iOS."
        }
    }

    private func apiKeyBinding(_ settings: SettingsStore, provider: ProviderID) -> Binding<String> {
        Binding(
            get: { settings.apiKey(for: provider) },
            set: { settings.setAPIKey($0, for: provider) }
        )
    }

    private func defaultModelBinding(_ settings: SettingsStore, provider: ProviderID) -> Binding<String> {
        Binding(
            get: { settings.defaultModel(for: provider) },
            set: { settings.setDefaultModel($0, for: provider) }
        )
    }

    private func extraDraftBinding(for provider: ProviderID) -> Binding<String> {
        Binding(
            get: { extraModelDrafts[provider.rawValue] ?? "" },
            set: { extraModelDrafts[provider.rawValue] = $0 }
        )
    }

    private var appVersionLabel: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}
