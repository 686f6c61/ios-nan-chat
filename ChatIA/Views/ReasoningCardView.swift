import SwiftUI

struct ReasoningCardView: View {
    @Environment(\.chatFontScale) private var fontScale
    let reasoning: String
    let isStreaming: Bool
    let hasVisibleAnswer: Bool

    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            Text(reasoning)
                .font(.system(size: fontScale.reasoningSize))
                .foregroundStyle(AppTheme.secondaryText)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "brain.head.profile")
                Text("Razonamiento")
                    .font(.subheadline.weight(.semibold))
                if isStreaming && !hasVisibleAnswer {
                    ThinkingPulse()
                    Text("Pensando…")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }
            .foregroundStyle(AppTheme.primaryText)
        }
        .padding(12)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AppTheme.hairline, lineWidth: 1)
        )
        .onAppear {
            isExpanded = isStreaming && !hasVisibleAnswer
        }
        .onChange(of: isStreaming) { _, streaming in
            if !streaming {
                isExpanded = false
            } else if !hasVisibleAnswer {
                isExpanded = true
            }
        }
        .onChange(of: hasVisibleAnswer) { _, hasAnswer in
            if hasAnswer && !isStreaming {
                isExpanded = false
            }
        }
    }
}

private struct ThinkingPulse: View {
    @State private var pulse = false

    var body: some View {
        Circle()
            .fill(AppTheme.accent)
            .frame(width: 7, height: 7)
            .opacity(pulse ? 0.25 : 1)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
            .accessibilityHidden(true)
    }
}
