import SwiftUI

public struct PopoverRootView: View {
    @Bindable var store: TimerStore
    let isFloatingWindow: Bool

    public init(store: TimerStore, isFloatingWindow: Bool = false) {
        self.store = store
        self.isFloatingWindow = isFloatingWindow
    }

    private var accent: Color {
        TimeCopTheme.accentColor(for: store)
    }

    private var secondaryAccent: Color {
        TimeCopTheme.secondaryAccentColor(for: store)
    }

    public var body: some View {
        ZStack {
            // Transparent backdrop lets macOS NSPopover's native Liquid Glass material refract the desktop,
            // enriched by a soft static phase-tinted radial bloom (0% idle GPU cost).
            AmbientAuraBackground(accent: accent, secondaryAccent: secondaryAccent)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.45), value: store.mode)
                .animation(.easeInOut(duration: 0.45), value: store.pomodoroPhase)

            switch store.activeTab {
            case .timer:
                TimerView(store: store, isFloatingWindow: isFloatingWindow)
                    .transition(.opacity)
            case .tasks:
                TasksView(store: store)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .settings:
                SettingsView(store: store)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.activeTab)
        .frame(width: TimeCopTheme.popoverWidth, height: TimeCopTheme.popoverHeight)
    }
}

private struct AmbientAuraBackground: View {
    let accent: Color
    let secondaryAccent: Color

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [
                    accent.opacity(0.16),
                    secondaryAccent.opacity(0.06),
                    Color.clear
                ],
                center: .center,
                startRadius: 12,
                endRadius: 210
            )
            .offset(y: -14)

            RadialGradient(
                colors: [
                    Color.white.opacity(0.09),
                    Color.clear
                ],
                center: .topLeading,
                startRadius: 0,
                endRadius: 240
            )
        }
        .allowsHitTesting(false)
    }
}
