import SwiftData
import SwiftUI

struct VoiceConversationView: View {
    let conversation: Conversation

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(SettingsStore.self) private var settings

    @State private var controller = VoiceConversationController()
    @State private var pulse = false

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            VStack(spacing: 20) {
                // Top bar
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Modo conversación por voz")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primaryText)
                        Text("\(settings.resolvedProvider(for: conversation).displayName) · \(settings.resolvedModel(for: conversation))")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button {
                        controller.stopAll()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                    .accessibilityLabel("Cerrar modo voz")
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                if let error = controller.errorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                        Text(error)
                            .font(.footnote)
                        Spacer()
                    }
                    .foregroundStyle(.white)
                    .padding(12)
                    .background(Color.red.opacity(0.85))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 20)
                }

                Spacer(minLength: 8)

                // Animated pulsing orb
                ZStack {
                    Circle()
                        .fill(orbColor.opacity(0.16))
                        .frame(width: 210, height: 210)
                        .scaleEffect(outerOrbScale)
                        .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulse)

                    Circle()
                        .fill(orbColor.opacity(0.28))
                        .frame(width: 156, height: 156)
                        .scaleEffect(1.0 + CGFloat(controller.audioLevel) * 0.28)
                        .animation(.easeOut(duration: 0.12), value: controller.audioLevel)

                    Circle()
                        .fill(orbColor.gradient)
                        .frame(width: 112, height: 112)
                        .shadow(color: orbColor.opacity(0.45), radius: 20, x: 0, y: 8)
                        .overlay {
                            Image(systemName: orbIcon)
                                .font(.system(size: 38, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                }
                .onTapGesture {
                    primaryAction()
                }

                VStack(spacing: 4) {
                    Text(controller.state.label)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppTheme.primaryText)
                    if let toolStatus = controller.activeToolStatus, !toolStatus.isEmpty {
                        Text(toolStatus)
                            .font(.caption)
                            .foregroundStyle(AppTheme.accent)
                    }
                }

                // Live subtitles
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if !controller.liveTranscript.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Tú")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.accent)
                                Text(controller.liveTranscript)
                                    .font(.body)
                                    .foregroundStyle(AppTheme.primaryText)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(12)
                            .background(AppTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        if !controller.assistantTranscript.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Asistente")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.green)
                                Text(controller.assistantTranscript)
                                    .font(.body)
                                    .foregroundStyle(AppTheme.primaryText)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(12)
                            .background(AppTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .frame(maxHeight: 210)

                Spacer(minLength: 4)

                // Secondary toggles
                HStack(spacing: 12) {
                    Button {
                        controller.autoListen.toggle()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: controller.autoListen ? "arrow.triangle.2.circlepath.circle.fill" : "arrow.triangle.2.circlepath.circle")
                            Text("Escucha continua")
                                .font(.footnote.weight(.medium))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(controller.autoListen ? AppTheme.accent.opacity(0.18) : AppTheme.surface)
                        .foregroundStyle(controller.autoListen ? AppTheme.accent : AppTheme.secondaryText)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        controller.toggleMute()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: controller.isMuted ? "mic.slash.fill" : "mic.fill")
                            Text(controller.isMuted ? "Silenciado" : "Silenciar")
                                .font(.footnote.weight(.medium))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(controller.isMuted ? Color.red.opacity(0.18) : AppTheme.surface)
                        .foregroundStyle(controller.isMuted ? .red : AppTheme.secondaryText)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                // Big primary action button
                Button {
                    primaryAction()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: primaryButtonIcon)
                            .font(.headline)
                        Text(primaryButtonTitle)
                            .font(.headline)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(primaryButtonColor.gradient)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
        }
        .onAppear {
            pulse = true
            controller.startSession(conversation: conversation, settings: settings, context: modelContext)
        }
        .onDisappear {
            controller.stopAll()
        }
    }

    private var orbColor: Color {
        switch controller.state {
        case .idle: return .gray
        case .listening: return AppTheme.accent
        case .thinking: return .indigo
        case .speaking: return .green
        }
    }

    private var orbIcon: String {
        switch controller.state {
        case .idle: return "mic"
        case .listening: return "waveform"
        case .thinking: return "sparkles"
        case .speaking: return "speaker.wave.3.fill"
        }
    }

    private var outerOrbScale: CGFloat {
        switch controller.state {
        case .idle: return 0.95
        case .listening, .thinking, .speaking: return pulse ? 1.12 : 0.94
        }
    }

    private var primaryButtonTitle: String {
        switch controller.state {
        case .speaking, .thinking:
            return "Interrumpir"
        case .listening:
            return controller.liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "Escuchando…"
                : "Enviar ahora"
        case .idle:
            return "Hablar"
        }
    }

    private var primaryButtonIcon: String {
        switch controller.state {
        case .speaking, .thinking: return "hand.raised.fill"
        case .listening: return "paperplane.fill"
        case .idle: return "mic.fill"
        }
    }

    private var primaryButtonColor: Color {
        switch controller.state {
        case .speaking, .thinking: return .orange
        case .listening: return AppTheme.accent
        case .idle: return AppTheme.accent
        }
    }

    private func primaryAction() {
        switch controller.state {
        case .speaking, .thinking:
            controller.interrupt()
        case .listening:
            if !controller.liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                controller.sendNow()
            } else {
                controller.toggleMute()
            }
        case .idle:
            controller.startListeningManually()
        }
    }
}
