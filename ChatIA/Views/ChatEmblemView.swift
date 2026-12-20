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
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                    .strokeBorder(AppTheme.hairline, lineWidth: 0.75)
            )
            .accessibilityHidden(true)
    }
}
