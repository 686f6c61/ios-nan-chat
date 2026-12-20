import SwiftUI

struct SplashView: View {
    var body: some View {
        ZStack {
            AppTheme.background
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                ChatEmblemView(size: 108)
                    .padding(.bottom, 28)

                Text(AppBranding.displayName)
                    .font(.system(size: 28, weight: .medium, design: .default))
                    .foregroundStyle(AppTheme.primaryText)

                Text(AppBranding.subtitle)
                    .font(.system(size: 16, weight: .light))
                    .foregroundStyle(AppTheme.secondaryText)
                    .padding(.top, 8)

                Spacer()

                VStack(spacing: 10) {
                    Image("HelmcodeLogo")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(height: 16)
                        .opacity(0.85)
                        .accessibilityLabel(AppBranding.studioName)

                    Text(AppBranding.versionFooter)
                        .font(.system(size: 12, weight: .regular, design: .monospaced))
                        .foregroundStyle(AppTheme.secondaryText)
                }
                .padding(.bottom, 28)
            }
            .padding(.horizontal, 24)
        }
    }
}

struct RootView: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(\.scenePhase) private var scenePhase

    @State private var showSplash = true
    @State private var splashOpacity = 1.0
    @State private var splashScale = 1.0
    @State private var contentOpacity = 0.0
    @State private var contentScale = 0.98
    @State private var isLocked = false
    @State private var isAuthenticating = false
    @State private var isPrivacyShieldVisible = false

    private var isDebugShowcaseLaunch: Bool {
#if DEBUG
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-flagship-arena")
            || args.contains("-flagship-tokens")
            || args.contains("-flagship-projects")
            || args.contains("-web-search-live")
            || args.contains("-a2ui-demo")
#else
        return false
#endif
    }

    var body: some View {
        ZStack {
            ContentView()
                .opacity(contentOpacity)
                .scaleEffect(contentScale)
                .blur(radius: (isLocked || isPrivacyShieldVisible) ? 18 : 0)

            if isPrivacyShieldVisible && !isLocked && !showSplash {
                ZStack {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .ignoresSafeArea()
                    VStack(spacing: 12) {
                        ChatEmblemView(size: 64)
                        Text(AppBranding.displayName)
                            .font(.headline)
                            .foregroundStyle(AppTheme.primaryText)
                        Label("Protegido en tu iPhone", systemImage: "lock.shield")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                }
                .transition(.opacity)
            }

            if isLocked && !showSplash {
                AppLockOverlayView {
                    triggerUnlock()
                }
                .transition(.opacity)
            }

            if showSplash {
                SplashView()
                    .opacity(splashOpacity)
                    .scaleEffect(splashScale)
                    .transition(.opacity)
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
        .task {
            if settings.faceIDLockEnabled && !isDebugShowcaseLaunch {
                isLocked = true
            }
            let delay: UInt64 = isDebugShowcaseLaunch ? 150_000_000 : 1_150_000_000
            try? await Task.sleep(nanoseconds: delay)
            withAnimation(.easeInOut(duration: isDebugShowcaseLaunch ? 0.15 : 0.45)) {
                splashOpacity = 0
                splashScale = 1.04
                contentOpacity = 1
                contentScale = 1
            }
            try? await Task.sleep(nanoseconds: isDebugShowcaseLaunch ? 180_000_000 : 480_000_000)
            showSplash = false
            if isLocked {
                triggerUnlock()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if !isDebugShowcaseLaunch {
                isPrivacyShieldVisible = settings.appSwitcherPrivacyEnabled && (phase != .active)
            } else {
                isPrivacyShieldVisible = false
            }

            guard settings.faceIDLockEnabled && !isDebugShowcaseLaunch else {
                isLocked = false
                return
            }
            switch phase {
            case .background:
                isLocked = true
            case .active:
                if isLocked && !showSplash {
                    triggerUnlock()
                }
            default:
                break
            }
        }
    }

    private func triggerUnlock() {
        guard !isAuthenticating else { return }
        isAuthenticating = true
        Task { @MainActor in
            let success = await BiometricAuthService.authenticate()
            if success {
                withAnimation(.easeOut(duration: 0.2)) {
                    isLocked = false
                }
            }
            isAuthenticating = false
        }
    }
}
