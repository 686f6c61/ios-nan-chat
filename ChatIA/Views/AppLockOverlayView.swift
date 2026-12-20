import SwiftUI

struct AppLockOverlayView: View {
    let onUnlock: () -> Void

    var body: some View {
        ZStack {
            AppTheme.background
                .ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()

                ChatEmblemView(size: 84)

                VStack(spacing: 6) {
                    Text(AppBranding.displayName)
                        .font(.title2.weight(.medium))
                        .foregroundStyle(AppTheme.primaryText)
                    Text("Conversaciones protegidas con \(BiometricAuthService.biometryDisplayName)")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.secondaryText)
                        .multilineTextAlignment(.center)
                }

                Button {
                    onUnlock()
                } label: {
                    Label("Desbloquear con \(BiometricAuthService.biometryDisplayName)", systemImage: BiometricAuthService.biometrySymbolName)
                        .font(.headline)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)

                Spacer()
            }
            .padding(24)
        }
    }
}
