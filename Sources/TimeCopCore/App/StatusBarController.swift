import AppKit
import SwiftUI

@MainActor
public final class StatusBarController: NSObject, NSPopoverDelegate {
    private struct IconKey: Hashable {
        let bucket: Int
        let isRunning: Bool
    }

    private let store: TimerStore
    private let statusItem: NSStatusItem
    private let popover: NSPopover

    private var iconCache: [IconKey: NSImage] = [:]
    private var lastRenderedTitle: String?
    private var lastIconKey: IconKey?
    private var lastPinnedState: Bool?

    public init(store: TimerStore) {
        self.store = store
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.popover = NSPopover()

        super.init()

        let hosting = NSHostingController(rootView: PopoverRootView(store: store))
        hosting.sizingOptions = []

        popover.contentSize = NSSize(width: TimeCopTheme.popoverWidth, height: TimeCopTheme.popoverHeight)
        popover.behavior = store.isPinned ? .applicationDefined : .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = hosting

        if let button = statusItem.button {
            button.imagePosition = .imageTrailing
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
            button.target = self
            button.action = #selector(handleStatusButtonClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        store.setPopoverVisible(false)
        store.onStateChange = { [weak self] in
            self?.updateStatusItem()
        }

        updateStatusItem()
    }

    public func updateStatusItem() {
        guard let button = statusItem.button else { return }
        let now = Date()

        let newTitle = store.liveMenuBarTitle(now: now)
        if newTitle != lastRenderedTitle {
            button.title = newTitle
            lastRenderedTitle = newTitle
        }

        let liveProgress = store.liveProgress(now: now)
        let key = IconKey(
            bucket: Int(round(liveProgress * 24.0)),
            isRunning: store.runState == .running
        )
        if key != lastIconKey {
            button.image = cachedTimerIcon(for: key)
            lastIconKey = key
        }

        if store.isPinned != lastPinnedState {
            popover.behavior = store.isPinned ? .applicationDefined : .transient
            lastPinnedState = store.isPinned
        }
    }

    // MARK: - NSPopoverDelegate

    public func popoverWillShow(_ notification: Notification) {
        store.setPopoverVisible(true)
        updateStatusItem()
    }

    public func popoverDidClose(_ notification: Notification) {
        store.setPopoverVisible(false)
    }

    // MARK: - Click & Menu Handling

    @objc private func handleStatusButtonClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover()
            return
        }

        let isRightClick = event.type == .rightMouseUp || event.modifierFlags.contains(.control)
        if isRightClick {
            showContextMenu(from: sender)
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            openPopover()
        }
    }

    @objc private func openPopover() {
        guard let button = statusItem.button else { return }
        store.setPopoverVisible(true)
        updateStatusItem()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func showContextMenu(from button: NSStatusBarButton) {
        let menu = NSMenu()

        let phaseLabel = store.mode == .pomodoro ? store.pomodoroPhase.label : "Timer"
        let liveTime = TimerStore.formatSeconds(store.liveRemainingSeconds())
        let header = NSMenuItem(
            title: "\(store.mode.displayName) · \(phaseLabel) (\(liveTime))",
            action: nil,
            keyEquivalent: ""
        )
        header.isEnabled = false
        menu.addItem(header)

        menu.addItem(.separator())

        let toggleItem = NSMenuItem(
            title: store.runState == .running ? "Pause" : "Start",
            action: #selector(menuToggleStartPause),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let addFiveItem = NSMenuItem(
            title: "+5 Minutes",
            action: #selector(menuAddFiveMinutes),
            keyEquivalent: ""
        )
        addFiveItem.target = self
        menu.addItem(addFiveItem)

        let resetItem = NSMenuItem(
            title: "Reset Timer",
            action: #selector(menuReset),
            keyEquivalent: ""
        )
        resetItem.target = self
        resetItem.isEnabled = !store.isAtFullDuration
        menu.addItem(resetItem)

        if store.mode == .pomodoro {
            let skipItem = NSMenuItem(
                title: "Skip Phase",
                action: #selector(menuSkipPhase),
                keyEquivalent: ""
            )
            skipItem.target = self
            menu.addItem(skipItem)
        }

        menu.addItem(.separator())

        let switchTitle = store.mode == .pomodoro ? "Switch to General Timer" : "Switch to Pomodoro"
        let switchItem = NSMenuItem(
            title: switchTitle,
            action: #selector(menuSwitchMode),
            keyEquivalent: ""
        )
        switchItem.target = self
        menu.addItem(switchItem)

        let openItem = NSMenuItem(
            title: "Open Time Cop",
            action: #selector(openPopover),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Time Cop",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        menu.addItem(quitItem)

        menu.popUp(
            positioning: nil,
            at: NSPoint(x: 0, y: button.bounds.height + 4),
            in: button
        )
    }

    @objc private func menuToggleStartPause() {
        store.toggleStartPause()
    }

    @objc private func menuAddFiveMinutes() {
        store.addMinutes(5)
    }

    @objc private func menuReset() {
        store.reset()
    }

    @objc private func menuSkipPhase() {
        store.skipPomodoroPhase()
    }

    @objc private func menuSwitchMode() {
        store.switchMode(store.mode == .pomodoro ? .general : .pomodoro)
    }

    private func cachedTimerIcon(for key: IconKey) -> NSImage {
        if let cached = iconCache[key] {
            return cached
        }
        let progress = Double(key.bucket) / 24.0
        let created = makeTimerIcon(progress: progress, isRunning: key.isRunning)
        iconCache[key] = created
        return created
    }

    private func makeTimerIcon(progress: Double, isRunning: Bool) -> NSImage {
        let size = NSSize(width: 16, height: 16)
        let image = NSImage(size: size, flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let radius: CGFloat = 6.2

            let trackPath = NSBezierPath()
            trackPath.appendArc(
                withCenter: center,
                radius: radius,
                startAngle: 0,
                endAngle: 360,
                clockwise: false
            )
            trackPath.lineWidth = 1.4
            NSColor.labelColor.withAlphaComponent(0.32).setStroke()
            trackPath.stroke()

            let clamped = min(1.0, max(0.0, progress))
            if clamped > 0.001 {
                let startAngle: CGFloat = 90
                let endAngle: CGFloat = 90 - CGFloat(clamped * 360.0)
                let arcPath = NSBezierPath()
                arcPath.appendArc(
                    withCenter: center,
                    radius: radius,
                    startAngle: startAngle,
                    endAngle: endAngle,
                    clockwise: true
                )
                arcPath.lineWidth = 1.7
                arcPath.lineCapStyle = .round
                NSColor.labelColor.setStroke()
                arcPath.stroke()
            }

            if isRunning {
                let dotRect = NSRect(x: center.x - 1.75, y: center.y - 1.75, width: 3.5, height: 3.5)
                let dotPath = NSBezierPath(ovalIn: dotRect)
                NSColor.labelColor.setFill()
                dotPath.fill()
            }

            return true
        }
        image.isTemplate = true
        return image
    }
}
