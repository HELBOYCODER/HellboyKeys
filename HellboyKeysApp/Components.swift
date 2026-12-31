import SwiftUI

struct HellboyCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: HellboyTheme.radiusLarge, style: .continuous)
                    .fill(HellboyTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: HellboyTheme.radiusLarge, style: .continuous)
                    .stroke(HellboyTheme.border.opacity(0.7), lineWidth: 1)
            )
    }
}

struct HellboyPrimaryButtonStyle: ButtonStyle {
    var fill: Color = HellboyTheme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .bold, design: .rounded))
            .foregroundColor(HellboyTheme.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(fill.opacity(configuration.isPressed ? 0.72 : 1.0))
            )
    }
}

struct HellboySecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundColor(HellboyTheme.text)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(HellboyTheme.elevated.opacity(configuration.isPressed ? 0.65 : 1.0))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(HellboyTheme.borderInput.opacity(0.6), lineWidth: 1)
            )
    }
}

struct HellboyBrandMark: View {
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(HellboyTheme.surface)
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .stroke(HellboyTheme.accent.opacity(0.8), lineWidth: 1.5)
            Image(systemName: "keyboard.badge.ellipsis")
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundColor(HellboyTheme.accent)
        }
        .frame(width: size, height: size)
    }
}

struct HellboyStatusPill: View {
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(color.opacity(0.14)))
    }
}
