import SwiftUI

enum TimeCopTheme {
    static let popoverWidth: CGFloat = 332
    static let popoverHeight: CGFloat = 456

    // Jewel-toned phase primary & secondary gradient stops
    static let focusCoral = Color(red: 0.96, green: 0.43, blue: 0.42)
    static let focusCoralLight = Color(red: 1.00, green: 0.62, blue: 0.52)

    static let shortBreakMint = Color(red: 0.24, green: 0.82, blue: 0.64)
    static let shortBreakMintLight = Color(red: 0.45, green: 0.93, blue: 0.78)

    static let longBreakSky = Color(red: 0.30, green: 0.66, blue: 0.98)
    static let longBreakSkyLight = Color(red: 0.54, green: 0.82, blue: 1.00)

    static let generalAmber = Color(red: 0.97, green: 0.58, blue: 0.28)
    static let generalAmberLight = Color(red: 1.00, green: 0.76, blue: 0.42)

    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    static let textMuted = Color.primary.opacity(0.42)
    static let divider = Color.primary.opacity(0.10)

    @MainActor
    static func accentColor(for store: TimerStore) -> Color {
        switch store.mode {
        case .general:
            return generalAmber
        case .pomodoro:
            switch store.pomodoroPhase {
            case .focus:
                return focusCoral
            case .shortBreak:
                return shortBreakMint
            case .longBreak:
                return longBreakSky
            }
        }
    }

    @MainActor
    static func secondaryAccentColor(for store: TimerStore) -> Color {
        switch store.mode {
        case .general:
            return generalAmberLight
        case .pomodoro:
            switch store.pomodoroPhase {
            case .focus:
                return focusCoralLight
            case .shortBreak:
                return shortBreakMintLight
            case .longBreak:
                return longBreakSkyLight
            }
        }
    }
}

extension View {
    func glassCardSurface(cornerRadius: CGFloat = 12, isHighlighted: Bool = false, accent: Color = .accentColor) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isHighlighted ? accent.opacity(0.14) : Color.primary.opacity(0.055))
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        isHighlighted ? accent.opacity(0.45) : Color.white.opacity(0.22),
                                        isHighlighted ? accent.opacity(0.18) : Color.white.opacity(0.04)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.75
                            )
                    )
            )
    }

    func interactiveCursor(
        _ style: PointerStyle = .link,
        hoverScale: CGFloat = 1.04,
        enabled: Bool = true
    ) -> some View {
        modifier(InteractiveCursorModifier(style: style, hoverScale: hoverScale, enabled: enabled))
    }
}

private struct InteractiveCursorModifier: ViewModifier {
    let style: PointerStyle
    let hoverScale: CGFloat
    let enabled: Bool

    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(enabled && isHovered ? hoverScale : 1.0)
            .brightness(enabled && isHovered ? 0.05 : 0.0)
            .animation(.easeOut(duration: 0.14), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
            .pointerStyle(enabled ? style : .default)
    }
}
