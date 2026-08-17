import SwiftUI

struct AppTokens {
    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 20
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let huge: CGFloat = 48
        static let screenMargin: CGFloat = 20
    }

    static let background = Color(red: 0.96, green: 0.95, blue: 0.91)
    static let surface = Color.white
    static let surfaceTinted = Color(red: 0.89, green: 0.94, blue: 0.90)
    static let textPrimary = Color(red: 0.08, green: 0.16, blue: 0.13)
    static let textSecondary = Color(red: 0.28, green: 0.37, blue: 0.33)
    static let accent = Color(red: 0.06, green: 0.43, blue: 0.27)
    static let accentWash = accent.opacity(0.12)
    static let accentGhost = accent.opacity(0.06)
    static let onAccent = Color.white
    static let success = Color(red: 0.15, green: 0.50, blue: 0.31)
    static let warning = Color(red: 0.78, green: 0.45, blue: 0.10)
    static let danger = Color(red: 0.72, green: 0.20, blue: 0.17)
    static let cardRadius: CGFloat = 16
    static let innerRadius: CGFloat = 8

    static let heroGradient = LinearGradient(
        colors: [Color(red: 0.05, green: 0.37, blue: 0.22), Color(red: 0.12, green: 0.58, blue: 0.35)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let displayFont = Font.system(size: 48, weight: .bold, design: .rounded)
    static let titleFont = Font.system(size: 28, weight: .bold, design: .default)
    static let headlineFont = Font.system(size: 17, weight: .semibold, design: .default)
    static let bodyFont = Font.system(size: 17, weight: .regular, design: .default)
    static let captionFont = Font.system(size: 13, weight: .regular, design: .default)
}

struct AppCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(AppTokens.Spacing.md)
            .background(
                RoundedRectangle(cornerRadius: AppTokens.cardRadius)
                    .fill(AppTokens.surface)
            )
            .shadow(color: AppTokens.textPrimary.opacity(0.08), radius: AppTokens.Spacing.xs, y: 2)
    }
}

extension View {
    func appCard() -> some View {
        modifier(AppCard())
    }
}

struct PrimaryCTAStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppTokens.headlineFont)
            .foregroundStyle(AppTokens.onAccent)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Capsule().fill(AppTokens.accent))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}
