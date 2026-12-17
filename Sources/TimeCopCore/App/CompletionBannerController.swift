import AppKit
import SwiftUI

@MainActor
final class CompletionBannerController {
    private var panel: NSPanel?

    func show(
        alert: CompletionAlert,
        onDismiss: @escaping () -> Void,
        onPrimaryAction: @escaping () -> Void
    ) {
        dismiss()

        let bannerWidth: CGFloat = 344
        let bannerHeight: CGFloat = alert.isSystemAudioMuted ? 124 : 102

        let view = CompletionBannerView(
            alert: alert,
            onDismiss: onDismiss,
            onPrimaryAction: onPrimaryAction
        )
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = []

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: bannerWidth, height: bannerHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.hidesOnDeactivate = false
        panel.acceptsMouseMovedEvents = true
        panel.contentViewController = hosting

        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let visible = screen.visibleFrame
            let origin = NSPoint(
                x: visible.maxX - bannerWidth - 16,
                y: visible.maxY - bannerHeight - 12
            )
            panel.setFrameOrigin(origin)
        }

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            panel.animator().alphaValue = 1
        }

        self.panel = panel
    }

    func dismiss() {
        guard let panel else { return }
        self.panel = nil
        panel.orderOut(nil)
    }
}

private struct CompletionBannerView: View {
    let alert: CompletionAlert
    let onDismiss: () -> Void
    let onPrimaryAction: () -> Void

    private var accent: Color {
        switch alert.mode {
        case .general:
            return TimeCopTheme.generalAmber
        case .pomodoro:
            switch alert.phase {
            case .focus: return TimeCopTheme.focusCoral
            case .shortBreak: return TimeCopTheme.shortBreakMint
            case .longBreak: return TimeCopTheme.longBreakSky
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                Image(systemName: "bell.and.waves.left.and.right.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 32, height: 32)
                    .glassEffect(.regular.tint(accent.opacity(0.28)), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(alert.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(TimeCopTheme.textPrimary)
                    Text(alert.body)
                        .font(.system(size: 11.5))
                        .foregroundStyle(TimeCopTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)
            }

            if alert.isSystemAudioMuted {
                HStack(spacing: 5) {
                    Image(systemName: "speaker.slash.fill")
                        .font(.system(size: 10.5))
                    Text("Mac speakers are muted — unmute to hear alarms")
                        .font(.system(size: 10.5, weight: .medium))
                }
                .foregroundStyle(TimeCopTheme.generalAmber)
            }

            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    Spacer()

                    Button("Dismiss", action: onDismiss)
                        .font(.system(size: 11.5, weight: .medium))
                        .buttonStyle(.glass)
                        .controlSize(.small)
                        .pointerStyle(.link)

                    Button(alert.primaryActionTitle, action: onPrimaryAction)
                        .font(.system(size: 11.5, weight: .semibold))
                        .buttonStyle(.glassProminent)
                        .tint(accent)
                        .controlSize(.small)
                        .pointerStyle(.link)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassEffect(.regular.tint(accent.opacity(0.18)), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
