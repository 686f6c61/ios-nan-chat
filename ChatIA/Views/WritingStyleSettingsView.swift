import SwiftUI

struct WritingStyleSettingsView: View {
    @Environment(SettingsStore.self) private var settings

    @State private var newRuleText = ""
    @State private var newTraitText = ""
    @State private var showFinalPreview = false
    @State private var showResetAlert = false
    @FocusState private var focusedField: Field?

    private enum Field {
        case trait
        case rule
    }

    private let personalityColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        @Bindable var settings = settings

        Form {
            // MARK: - 1. Personality Selector Cards
            Section {
                LazyVGrid(columns: personalityColumns, spacing: 10) {
                    ForEach(WritingStyleConfig.Personality.allCases) { item in
                        personalityCard(item, isSelected: settings.writingStyle.personality == item) {
                            settings.writingStyle.personality = item
                        }
                    }
                }
                .padding(.vertical, 4)
                .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                .listRowBackground(Color.clear)
            } header: {
                Text("Personalidad base")
            } footer: {
                if let instr = settings.writingStyle.personality.instruction {
                    Text(instr)
                } else if settings.writingStyle.personality == .custom {
                    Text("Añade tus propios rasgos de personalidad y tono justo debajo.")
                } else {
                    Text("Sin tono adicional. Puedes combinar cualquier personalidad con rasgos y reglas rápidas.")
                }
            }

            // MARK: - 2. Personality Traits (Instant Inline + Chips)
            Section {
                HStack(spacing: 8) {
                    TextField("Ej.: Pragmático, estilo CTO directo", text: $newTraitText)
                        .focused($focusedField, equals: .trait)
                        .submitLabel(.done)
                        .onSubmit(addTrait)

                    Button(action: addTrait) {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(canAddTrait ? BrandTheme.accent : AppTheme.surfaceRaised)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canAddTrait)
                    .accessibilityLabel("Añadir rasgo de personalidad")
                }

                if !settings.writingStyle.customPersonalityTraits.isEmpty {
                    StyleFlowLayout(spacing: 8) {
                        ForEach(settings.writingStyle.customPersonalityTraits, id: \.self) { trait in
                            removableChip(text: trait) {
                                settings.writingStyle.removePersonalityTrait(trait)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                let unusedSuggestions = WritingStyleConfig.suggestedPersonalityTraits.filter { suggestion in
                    !settings.writingStyle.customPersonalityTraits.contains {
                        $0.caseInsensitiveCompare(suggestion) == .orderedSame
                    }
                }
                if !unusedSuggestions.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Sugerencias de un toque")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                        StyleFlowLayout(spacing: 6) {
                            ForEach(unusedSuggestions, id: \.self) { suggestion in
                                Button {
                                    settings.writingStyle.addPersonalityTrait(suggestion)
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "plus")
                                            .font(.caption2.weight(.semibold))
                                        Text(suggestion)
                                            .font(.caption)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(AppTheme.surface)
                                    .foregroundStyle(AppTheme.secondaryText)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(AppTheme.hairline, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            } header: {
                Text("Rasgos y matices de tono")
            }

            // MARK: - 3. Quick One-Tap Writing Rule Chips
            Section {
                StyleFlowLayout(spacing: 8) {
                    quickRuleChip(
                        "Sin rayas largas (—)",
                        icon: "minus.circle",
                        isOn: $settings.writingStyle.forbidEmDash
                    )
                    quickRuleChip(
                        "Sin frases de relleno",
                        icon: "sparkles.slash",
                        isOn: $settings.writingStyle.noFiller
                    )
                    quickRuleChip(
                        "Ir al grano primero",
                        icon: "arrow.right.circle",
                        isOn: $settings.writingStyle.directLead
                    )
                    quickRuleChip(
                        "Respuestas breves",
                        icon: "text.alignleft",
                        isOn: $settings.writingStyle.conciseMode
                    )
                    quickRuleChip(
                        "Tuteo cercano",
                        icon: "person.wave.2",
                        isOn: $settings.writingStyle.informalTu
                    )
                    quickRuleChip(
                        "Español de España",
                        icon: "globe.europe.africa",
                        isOn: $settings.writingStyle.spainSpanish
                    )
                    quickRuleChip(
                        "Usar listas claras",
                        icon: "list.bullet",
                        isOn: Binding(
                            get: { settings.writingStyle.useClearLists },
                            set: { newValue in
                                settings.writingStyle.useClearLists = newValue
                                if newValue { settings.writingStyle.avoidUnnecessaryLists = false }
                            }
                        )
                    )
                    quickRuleChip(
                        "Prosa sin listas",
                        icon: "text.justify.left",
                        isOn: Binding(
                            get: { settings.writingStyle.avoidUnnecessaryLists },
                            set: { newValue in
                                settings.writingStyle.avoidUnnecessaryLists = newValue
                                if newValue { settings.writingStyle.useClearLists = false }
                            }
                        )
                    )
                    quickRuleChip(
                        "Sin emojis",
                        icon: "face.smiling",
                        isOn: $settings.writingStyle.noEmojis
                    )
                    quickRuleChip(
                        "Cuestionar supuestos",
                        icon: "questionmark.circle",
                        isOn: $settings.writingStyle.challengeAssumptions
                    )
                    quickRuleChip(
                        "Código sin comentarios obvios",
                        icon: "chevron.left.forwardslash.chevron.right",
                        isOn: $settings.writingStyle.cleanCodeNoObviousComments
                    )
                }
                .padding(.vertical, 6)
            } header: {
                Text("Reglas rápidas de escritura")
            } footer: {
                Text("Activa o desactiva cualquier regla con un toque. Se aplican a todos los chats, Modo Arena y Modo voz.")
            }

            // MARK: - 4. Instant "+ Añadir regla" Bar + Removable Rules List
            Section {
                HStack(spacing: 8) {
                    TextField("Ej.: Responde siempre con ejemplos reales", text: $newRuleText)
                        .focused($focusedField, equals: .rule)
                        .submitLabel(.done)
                        .onSubmit(addRule)

                    Button(action: addRule) {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(canAddRule ? BrandTheme.accent : AppTheme.surfaceRaised)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canAddRule)
                    .accessibilityLabel("Añadir regla de escritura")
                }

                if settings.writingStyle.customRuleItems.isEmpty {
                    Text("Aún no has añadido reglas propias. Escribe una arriba y pulsa «+».")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.secondaryText)
                } else {
                    ForEach(settings.writingStyle.customRuleItems, id: \.self) { rule in
                        HStack(alignment: .center, spacing: 10) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(BrandTheme.accentText)
                            Text(rule)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.primaryText)
                            Spacer(minLength: 0)
                            Button {
                                settings.writingStyle.removeWritingRule(rule)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.body)
                                    .foregroundStyle(AppTheme.secondaryText)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Eliminar regla")
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { offsets in
                        for index in offsets.sorted(by: >) {
                            if settings.writingStyle.customRuleItems.indices.contains(index) {
                                settings.writingStyle.customRuleItems.remove(at: index)
                            }
                        }
                    }
                }
            } header: {
                Text("Tus reglas de escritura")
            }

            // MARK: - 5. Live Collapsed Preview & Reset
            Section {
                DisclosureGroup("Ver instrucciones finales", isExpanded: $showFinalPreview) {
                    if let preview = settings.writingStyle.promptBlock() {
                        Text(preview)
                            .font(.caption.monospaced())
                            .foregroundStyle(AppTheme.secondaryText)
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(AppTheme.hairline, lineWidth: 0.75)
                            )
                            .padding(.vertical, 4)
                    } else {
                        Text("No hay reglas activas ahora mismo. El modelo responderá con su estilo por defecto.")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.secondaryText)
                            .padding(.vertical, 4)
                    }
                }

                if settings.writingStyle.hasActiveRules {
                    Button(role: .destructive) {
                        showResetAlert = true
                    } label: {
                        Label("Restablecer personalidad y reglas", systemImage: "arrow.counterclockwise")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle("Personalidad y escritura")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            settings.writingStyle.migrateLegacyTextIfNeeded()
        }
        .alert("Restablecer estilo", isPresented: $showResetAlert) {
            Button("Cancelar", role: .cancel) {}
            Button("Restablecer", role: .destructive) {
                settings.writingStyle = WritingStyleConfig()
            }
        } message: {
            Text("Se desactivarán todas las reglas y rasgos personalizados de personalidad y escritura.")
        }
    }

    private var canAddTrait: Bool {
        !newTraitText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var canAddRule: Bool {
        !newRuleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func addTrait() {
        let trimmed = newTraitText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        settings.writingStyle.addPersonalityTrait(trimmed)
        newTraitText = ""
    }

    private func addRule() {
        let trimmed = newRuleText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        settings.writingStyle.addWritingRule(trimmed)
        newRuleText = ""
    }

    private func personalityCard(
        _ item: WritingStyleConfig.Personality,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: item.icon)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(isSelected ? BrandTheme.accentText : AppTheme.secondaryText)
                    Spacer(minLength: 0)
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(BrandTheme.accentText)
                    }
                }
                Text(item.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.primaryText)
                    .lineLimit(1)
                Text(item.shortDescription)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
            .padding(10)
            .background(isSelected ? BrandTheme.accentDim : AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isSelected ? BrandTheme.accentBorder : AppTheme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func quickRuleChip(_ title: String, icon: String, isOn: Binding<Bool>) -> some View {
        let active = isOn.wrappedValue
        return Button {
            isOn.wrappedValue.toggle()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: active ? "checkmark" : icon)
                    .font(.caption2.weight(.semibold))
                Text(title)
                    .font(.caption.weight(.medium))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(active ? BrandTheme.accentDim : AppTheme.surface)
            .foregroundStyle(active ? BrandTheme.accentText : AppTheme.primaryText)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(active ? BrandTheme.accentBorder : AppTheme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func removableChip(text: String, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 5) {
            Text(text)
                .font(.caption.weight(.medium))
                .foregroundStyle(BrandTheme.accentText)
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(BrandTheme.accentText)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Eliminar \(text)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(BrandTheme.accentDim)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .strokeBorder(BrandTheme.accentBorder, lineWidth: 1)
        )
    }
}

/// Clean wrapping flow layout for one-tap rule and trait chips.
private struct StyleFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : x, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
    }
}
