import Charts
import SwiftData
import SwiftUI

struct TokenUsageAdminView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TokenUsageRecord.timestamp, order: .reverse) private var records: [TokenUsageRecord]

    @State private var selectedMonthKey: String = "ALL"
    @State private var showResetConfirmation = false

    private struct MonthOption: Identifiable, Hashable {
        let key: String
        let label: String
        var id: String { key }
    }

    private struct ProviderSummary: Identifiable {
        let providerID: String
        let providerName: String
        let promptTokens: Int
        let completionTokens: Int
        let totalTokens: Int
        let requestCount: Int
        var id: String { providerID }
    }

    private struct ModelSummary: Identifiable {
        let key: String
        let model: String
        let providerName: String
        let promptTokens: Int
        let completionTokens: Int
        let totalTokens: Int
        let requestCount: Int
        var id: String { key }
    }

    private static let monthKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private static let monthLabelFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "LLLL yyyy"
        f.locale = Locale(identifier: "es_ES")
        return f
    }()

    private var availableMonths: [MonthOption] {
        var seen = Set<String>()
        var list: [MonthOption] = [MonthOption(key: "ALL", label: "Todos los meses")]
        for record in records {
            let key = Self.monthKeyFormatter.string(from: record.timestamp)
            if seen.insert(key).inserted {
                let raw = Self.monthLabelFormatter.string(from: record.timestamp)
                let capitalized = raw.prefix(1).uppercased() + raw.dropFirst()
                list.append(MonthOption(key: key, label: capitalized))
            }
        }
        return list
    }

    private var filteredRecords: [TokenUsageRecord] {
        if selectedMonthKey == "ALL" { return records }
        return records.filter { Self.monthKeyFormatter.string(from: $0.timestamp) == selectedMonthKey }
    }

    private var totalPrompt: Int {
        filteredRecords.reduce(0) { $0 + $1.promptTokens }
    }

    private var totalCompletion: Int {
        filteredRecords.reduce(0) { $0 + $1.completionTokens }
    }

    private var totalAll: Int {
        filteredRecords.reduce(0) { $0 + $1.totalTokens }
    }

    private var hasEstimated: Bool {
        filteredRecords.contains(where: \.isEstimated)
    }

    private var byProvider: [ProviderSummary] {
        let grouped = Dictionary(grouping: filteredRecords, by: \.providerID)
        return grouped.map { id, items in
            ProviderSummary(
                providerID: id,
                providerName: items.first?.providerName ?? id,
                promptTokens: items.reduce(0) { $0 + $1.promptTokens },
                completionTokens: items.reduce(0) { $0 + $1.completionTokens },
                totalTokens: items.reduce(0) { $0 + $1.totalTokens },
                requestCount: items.count
            )
        }.sorted { $0.totalTokens > $1.totalTokens }
    }

    private var byModel: [ModelSummary] {
        let grouped = Dictionary(grouping: filteredRecords) { "\($0.providerID)::\($0.model)" }
        return grouped.map { key, items in
            ModelSummary(
                key: key,
                model: items.first?.model ?? "desconocido",
                providerName: items.first?.providerName ?? "",
                promptTokens: items.reduce(0) { $0 + $1.promptTokens },
                completionTokens: items.reduce(0) { $0 + $1.completionTokens },
                totalTokens: items.reduce(0) { $0 + $1.totalTokens },
                requestCount: items.count
            )
        }.sorted { $0.totalTokens > $1.totalTokens }
    }

    var body: some View {
        List {
            Section {
                Picker("Periodo", selection: $selectedMonthKey) {
                    ForEach(availableMonths) { option in
                        Text(option.label).tag(option.key)
                    }
                }
            } header: {
                Text("Filtro por mes")
            }

            Section {
                HStack(spacing: 10) {
                    metricCard(title: "Entrada", value: TokenFormatter.number(totalPrompt), icon: "arrow.up.circle.fill", tint: .blue)
                    metricCard(title: "Salida", value: TokenFormatter.number(totalCompletion), icon: "arrow.down.circle.fill", tint: .green)
                    metricCard(title: "Total", value: TokenFormatter.compact(totalAll), icon: "sum", tint: AppTheme.accent)
                }
                .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
                .listRowBackground(Color.clear)
            } header: {
                Text("Resumen de tokens")
            } footer: {
                Text(
                    hasEstimated
                        ? "\(filteredRecords.count) respuestas registradas. Algunos proveedores no devuelven conteo exacto y se estiman automáticamente."
                        : "\(filteredRecords.count) respuestas registradas con conteo exacto de tokens."
                )
            }

            if filteredRecords.isEmpty {
                Section {
                    ContentUnavailableView(
                        "Sin consumo registrado",
                        systemImage: "chart.bar",
                        description: Text("Cuando envíes mensajes en chats normales o en Modo Arena verás aquí el desglose de tokens por proveedor, mes y modelo.")
                    )
                    .listRowBackground(Color.clear)
                }
            } else {
                Section("Desglose por proveedor") {
                    Chart(byProvider) { item in
                        BarMark(
                            x: .value("Tokens", item.totalTokens),
                            y: .value("Proveedor", item.providerName)
                        )
                        .foregroundStyle(providerColor(for: item.providerID))
                        .cornerRadius(6)
                        .annotation(position: .trailing) {
                            Text(TokenFormatter.compact(item.totalTokens))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(AppTheme.secondaryText)
                                .monospacedDigit()
                        }
                    }
                    .chartXAxis(.hidden)
                    .frame(height: max(100, CGFloat(byProvider.count) * 44))
                    .padding(.vertical, 6)

                    ForEach(byProvider) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(providerColor(for: item.providerID))
                                    .frame(width: 9, height: 9)
                                Text(item.providerName)
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(TokenFormatter.number(item.totalTokens) + " tok")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                            }
                            HStack(spacing: 12) {
                                Text("Entrada: \(TokenFormatter.number(item.promptTokens))")
                                Text("Salida: \(TokenFormatter.number(item.completionTokens))")
                                Spacer()
                                Text("\(item.requestCount) resp.")
                            }
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                            .monospacedDigit()
                        }
                        .padding(.vertical, 2)
                    }
                }

                Section("Desglose por modelo") {
                    ForEach(byModel) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(item.model)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Spacer()
                                Text(TokenFormatter.number(item.totalTokens) + " tok")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                            }
                            HStack(spacing: 8) {
                                Text(item.providerName)
                                    .font(.caption2.weight(.medium))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(AppTheme.surface)
                                    .clipShape(Capsule())
                                Text("In \(TokenFormatter.compact(item.promptTokens))")
                                Text("Out \(TokenFormatter.compact(item.completionTokens))")
                                Spacer()
                                Text("\(item.requestCount)×")
                            }
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                            .monospacedDigit()
                        }
                        .padding(.vertical, 2)
                    }
                }

                Section {
                    Button(role: .destructive) {
                        showResetConfirmation = true
                    } label: {
                        Label("Reiniciar historial de tokens", systemImage: "trash")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle("Consumo de tokens")
        .navigationBarTitleDisplayMode(.inline)
        .alert("¿Reiniciar historial de tokens?", isPresented: $showResetConfirmation) {
            Button("Cancelar", role: .cancel) {}
            Button("Reiniciar", role: .destructive) {
                resetHistory()
            }
        } message: {
            Text("Se eliminarán todos los registros de consumo de tokens. Tus conversaciones no se verán afectadas.")
        }
    }

    private func providerColor(for providerID: String) -> Color {
        switch providerID {
        case ProviderID.nanBuilders.rawValue, "nan_builders":
            return BrandTheme.accent
        case ProviderID.openAI.rawValue:
            return .teal
        case ProviderID.anthropic.rawValue:
            return .orange
        default:
            return .purple
        }
    }

    private func metricCard(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }
            Text(value)
                .font(.headline.weight(.semibold))
                .foregroundStyle(AppTheme.primaryText)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AppTheme.hairline, lineWidth: 0.75)
        )
    }

    private func resetHistory() {
        for record in records {
            modelContext.delete(record)
        }
        try? modelContext.save()
        selectedMonthKey = "ALL"
    }
}
