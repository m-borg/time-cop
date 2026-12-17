import AppKit
import Observation
import SwiftUI

@MainActor
@Observable
public final class MenuBarDisplayState {
    public var title: String = ""
    public var isActive: Bool = false

    @ObservationIgnored public let activeIcon: NSImage
    @ObservationIgnored public let inactiveIcon: NSImage

    public init() {
        self.activeIcon = Self.loadMenuBarIcon(named: "menubar-active", fallbackSymbol: "timer.circle.fill")
        self.inactiveIcon = Self.loadMenuBarIcon(named: "menubar-inactive", fallbackSymbol: "timer")
    }

    private static func loadMenuBarIcon(named name: String, fallbackSymbol: String) -> NSImage {
        let url = Bundle.main.url(forResource: name, withExtension: "png")
            ?? Bundle.module.url(forResource: name, withExtension: "png")

        if let url, let image = NSImage(contentsOf: url) {
            image.size = NSSize(width: 18, height: 18)
            image.isTemplate = true
            return image
        }

        let fallback = NSImage(systemSymbolName: fallbackSymbol, accessibilityDescription: "Time Cop")
            ?? NSImage(size: NSSize(width: 18, height: 18))
        fallback.isTemplate = true
        return fallback
    }
}

@MainActor
public final class TimeCopController {
    public let store: TimerStore
    public let menuBarState: MenuBarDisplayState

    private let completionBanner = CompletionBannerController()
    private var visibleSurfaceCount = 0

    public init() {
        self.store = TimerStore()
        self.menuBarState = MenuBarDisplayState()

        store.setPopoverVisible(false)
        store.onStateChange = { [weak self] in
            self?.syncMenuBarState()
        }
        store.onCompletionAlert = { [weak self] alert in
            guard let self else { return }
            if let alert {
                self.completionBanner.show(
                    alert: alert,
                    onDismiss: { [weak self] in
                        self?.store.dismissCompletionAlert()
                    },
                    onPrimaryAction: { [weak self] in
                        guard let self else { return }
                        self.store.dismissCompletionAlert()
                        if self.store.runState != .running {
                            self.store.start()
                        }
                    }
                )
            } else {
                self.completionBanner.dismiss()
            }
        }

        syncMenuBarState()
    }

    public func surfaceDidAppear() {
        visibleSurfaceCount += 1
        store.setPopoverVisible(true)
        syncMenuBarState()
    }

    public func surfaceDidDisappear() {
        visibleSurfaceCount = max(0, visibleSurfaceCount - 1)
        store.setPopoverVisible(visibleSurfaceCount > 0)
    }

    public func syncMenuBarState() {
        let now = Date()
        let newTitle = store.liveMenuBarTitle(now: now).trimmingCharacters(in: .whitespaces)
        if menuBarState.title != newTitle {
            menuBarState.title = newTitle
        }

        let isActive = store.runState == .running
        if menuBarState.isActive != isActive {
            menuBarState.isActive = isActive
        }
    }
}

public struct MenuBarLabelView: View {
    let state: MenuBarDisplayState

    public init(state: MenuBarDisplayState) {
        self.state = state
    }

    public var body: some View {
        HStack(spacing: 6) {
            Image(nsImage: state.isActive ? state.activeIcon : state.inactiveIcon)
            if !state.title.isEmpty {
                Text(" \(state.title)")
                    .monospacedDigit()
            }
        }
    }
}
