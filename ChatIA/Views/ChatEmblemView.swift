import SwiftUI

struct ChatEmblemView: View {
    var size: CGFloat = 92

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: AppTheme.splashCornerRadius, style: .continuous)
                .fill(AppTheme.splashSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.splashCornerRadius, style: .continuous)
                        .strokeBorder(AppTheme.splashBorder, lineWidth: 1)
                )
                .shadow(color: AppTheme.accent.opacity(0.28), radius: 18, x: 0, y: 8)

            GeometricChatMark()
                .frame(width: size * 0.46, height: size * 0.40)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct GeometricChatMark: View {
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: w * 0.18, style: .continuous)
                    .fill(AppTheme.accent)
                    .frame(width: w, height: h * 0.78)
                    .overlay(alignment: .center) {
                        HStack(spacing: w * 0.10) {
                            Circle().fill(Color.white).frame(width: w * 0.10, height: w * 0.10)
                            Circle().fill(Color.white).frame(width: w * 0.10, height: w * 0.10)
                            Circle().fill(Color.white).frame(width: w * 0.10, height: w * 0.10)
                        }
                        .offset(y: -h * 0.04)
                    }

                Path { path in
                    path.move(to: CGPoint(x: w * 0.18, y: h * 0.70))
                    path.addLine(to: CGPoint(x: w * 0.10, y: h))
                    path.addLine(to: CGPoint(x: w * 0.40, y: h * 0.74))
                    path.closeSubpath()
                }
                .fill(AppTheme.accent)
            }
        }
    }
}
