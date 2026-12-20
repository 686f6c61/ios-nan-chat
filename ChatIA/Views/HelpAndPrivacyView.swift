import SwiftUI

struct HelpAndPrivacyView: View {
    @Environment(SettingsStore.self) private var settings

    private var storedKeyCount: Int {
        KeychainService.storedSecretCount()
    }

    private var allEndpointsSecureOrLocal: Bool {
        settings.allProfiles.allSatisfy { profile in
            SecurityGuard.isEndpointSecureOrLocal(settings.baseURL(for: profile.id))
        }
    }

    private var insecureProviderNames: [String] {
        settings.allProfiles.compactMap { profile in
            let url = settings.baseURL(for: profile.id)
            return SecurityGuard.isEndpointSecureOrLocal(url) ? nil : profile.displayName
        }
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    ChatEmblemView(size: 46)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(AppBranding.displayName)
                            .font(.headline.weight(.medium))
                            .foregroundStyle(AppTheme.primaryText)
                        HStack(spacing: 6) {
                            Text("by")
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                            Image("HelmcodeLogo")
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .frame(height: 15)
                                .accessibilityLabel(AppBranding.studioName)
                        }
                        Link(destination: AppBranding.authorURL) {
                            Text("Desarrollado por \(AppBranding.authorHandle)")
                                .font(.caption)
                                .foregroundStyle(BrandTheme.accentText)
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 4)
            }

            Section {
                diagnosticRow(
                    title: "Bloqueo con \(BiometricAuthService.biometryDisplayName)",
                    subtitle: settings.faceIDLockEnabled
                        ? "Activo al abrir la app y al volver de segundo plano."
                        : "Desactivado. Actívalo en Ajustes → Privacidad y seguridad.",
                    isGood: settings.faceIDLockEnabled
                )

                diagnosticRow(
                    title: "Protección en selector de apps",
                    subtitle: settings.appSwitcherPrivacyEnabled
                        ? "Difumina la pantalla al cambiar de app para evitar capturas."
                        : "Desactivado. Actívalo en Ajustes → Privacidad y seguridad.",
                    isGood: settings.appSwitcherPrivacyEnabled
                )

                diagnosticRow(
                    title: "Claves en Llavero local cifrado",
                    subtitle: storedKeyCount == 0
                        ? "No hay claves guardadas todavía. Se cifran con WhenUnlockedThisDeviceOnly."
                        : "\(storedKeyCount) clave(s) protegidas solo en este iPhone (sin iCloud ni copias sin cifrar).",
                    isGood: true
                )

                diagnosticRow(
                    title: "Endpoints verificados (HTTPS / local)",
                    subtitle: allEndpointsSecureOrLocal
                        ? "Todos los proveedores usan HTTPS o red local segura."
                        : "Revisa el protocolo HTTP en: \(insecureProviderNames.joined(separator: ", ")).",
                    isGood: allEndpointsSecureOrLocal
                )
            } header: {
                Text("Diagnóstico rápido de seguridad")
            } footer: {
                Text("Estado comprobado en tiempo real en este iPhone sin salir del dispositivo.")
            }

            Section {
                infoRow(
                    icon: "iphone.gen3",
                    tint: AppTheme.accent,
                    title: "Todo se queda en tu iPhone",
                    detail: "Chats, proyectos, recuerdos, presets, historial de tokens y documentos extraídos se guardan únicamente en la base de datos local (SwiftData) de tu dispositivo. NaN Chat no tiene servidores propios ni telemetría."
                )
                infoRow(
                    icon: "arrow.left.arrow.right.circle",
                    tint: .teal,
                    title: "Conexión directa con tu proveedor",
                    detail: "Tus mensajes viajan directamente desde tu iPhone a la API del proveedor que elijas (NaN Builders, OpenAI, Claude o tus proveedores propios). Si activas la pastilla Web, las búsquedas van directo a DuckDuckGo, Tavily o Brave."
                )
            } header: {
                Text("Arquitectura 100 % local")
            }

            Section {
                infoRow(
                    icon: "key.fill",
                    tint: .indigo,
                    title: "Llavero cifrado solo en este dispositivo",
                    detail: "Cada clave se guarda en el Keychain de iOS con kSecAttrAccessibleWhenUnlockedThisDeviceOnly: no se puede leer con el iPhone bloqueado, no se sube a iCloud Keychain y nunca entra en copias de seguridad sin cifrar."
                )
                infoRow(
                    icon: "lock.shield",
                    tint: .green,
                    title: "Red endurecida sin caché ni fugas",
                    detail: "Las peticiones usan sesiones efímeras sin caché en disco ni cookies, exigen HTTPS (salvo localhost/.local), eliminan cabeceras Authorization/x-api-key en redirecciones a otro dominio y ocultan claves en cualquier mensaje de error."
                )
                infoRow(
                    icon: "externaldrive.badge.checkmark",
                    tint: .blue,
                    title: "Copias JSON sin secretos",
                    detail: "Cuando exportas una copia de seguridad desde Ajustes, el archivo JSON guarda tus chats, proyectos, recuerdos, presets y modelos ocultos, pero nunca incluye ninguna API key."
                )
                infoRow(
                    icon: "checklist.checked",
                    tint: .orange,
                    title: "Buenas prácticas recomendadas",
                    detail: "• Activa Face ID en Ajustes → Privacidad y seguridad.\n• Pon límites de gasto mensual en cada proveedor.\n• Crea claves dedicadas solo para tu móvil y rótalas si sospechas exposición.\n• Evita hacer capturas de pantalla mientras introduces una clave."
                )
            } header: {
                Text("Seguridad de tus API keys")
            }

            Section {
                guideRow(icon: "sparkles", title: "NaN Builders y proveedores integrados", text: "NaN Builders viene listo como proveedor principal junto a OpenAI y Claude (Anthropic).")
                guideRow(icon: "server.rack", title: "Proveedores propios (OpenRouter, Ollama…)", text: "En Ajustes → Proveedores y modelos libres puedes añadir cualquier API compatible con OpenAI o Anthropic, como OpenRouter, Ollama, LM Studio o tu servidor local.")
                guideRow(icon: "eye.slash", title: "Ocultar modelos que no usas", text: "Cuando un proveedor lista decenas o cientos de modelos, entra en «Gestionar modelos» para buscar y dejar visibles solo tus favoritos.")
                guideRow(icon: "globe", title: "Búsqueda web y lectura de enlaces", text: "Activa la pastilla Web en el chat para consultar internet (DuckDuckGo sin clave por defecto, o Tavily/Brave en Ajustes) y ver fuentes clicables.")
                guideRow(icon: "waveform", title: "Modo conversación por voz", text: "Dictado continuo en español con detección de silencio y lectura frase a frase 100 % nativa en iOS.")
                guideRow(icon: "folder", title: "Proyectos y Memoria local", text: "Agrupa chats por proyecto con prompt y documentos fijos, y guarda hechos tuyos en Memoria para no repetir contexto.")
                guideRow(icon: "square.split.2x1", title: "Modo Arena y Chat temporal", text: "Compara dos modelos en paralelo con Arena o abre un Chat temporal que desaparece al cerrarlo sin tocar el historial.")
                guideRow(icon: "square.and.arrow.up", title: "Copias de seguridad JSON", text: "Exporta e importa todo tu espacio en JSON desde Ajustes (siempre sin claves API).")
            } header: {
                Text("Guía rápida de NaN Chat")
            }

            Section {
                infoRow(
                    icon: "exclamationmark.bubble.fill",
                    tint: .orange,
                    title: "Respuestas generadas por IA externa",
                    detail: "Las respuestas provienen de los modelos de terceros que tú configuras y pueden contener imprecisiones. No sustituyen asesoramiento médico, legal ni financiero."
                )
                infoRow(
                    icon: "arrow.left.arrow.right.circle.fill",
                    tint: AppTheme.accent,
                    title: "Envío directo a tu proveedor",
                    detail: "Tus mensajes y adjuntos viajan directamente desde tu iPhone al proveedor que elijas, sujetos a los términos y política de privacidad de dicho proveedor."
                )
            } header: {
                Text("Aviso sobre modelos de IA")
            }

            Section {
                Link(destination: URL(string: "https://github.com/686f6c61/ios-nan-chat/blob/main/PRIVACY.md")!) {
                    Label("Política de privacidad", systemImage: "hand.raised.fill")
                }
                Link(destination: URL(string: "https://github.com/686f6c61/ios-nan-chat/issues")!) {
                    Label("Soporte e incidencias", systemImage: "lifepreserver.fill")
                }
                Link(destination: AppBranding.authorURL) {
                    Label("Desarrollado por \(AppBranding.authorHandle)", systemImage: "person.crop.circle")
                }
            } header: {
                Text("Información legal y soporte")
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle("Ayuda y privacidad")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func diagnosticRow(title: String, subtitle: String, isGood: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: isGood ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundStyle(isGood ? .green : .orange)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryText)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func infoRow(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(tint)
                .frame(width: 24)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryText)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func guideRow(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(AppTheme.accent)
                .frame(width: 22)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryText)
                Text(text)
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
        .padding(.vertical, 2)
    }
}
