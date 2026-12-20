import SwiftUI

struct ChatEmblemView: View {
    var size: CGFloat = 92

    var body: some View {
        Image("LaunchEmblem")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
            .shadow(color: AppTheme.accent.opacity(0.24), radius: 16, x: 0, y: 8)
            .accessibilityHidden(true)
    }
}
