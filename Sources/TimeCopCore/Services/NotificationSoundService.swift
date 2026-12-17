import AppKit
import Foundation
import UserNotifications

public protocol SoundNotifying {
    func notifyCompletion(title: String, body: String, soundName: String)
    func playSound(named soundName: String)
    func playTick()
}

public final class NotificationSoundService: SoundNotifying {
    private var activeSound: NSSound?
    private var hasRequestedNotificationAuth = false

    public init() {}

    public func playSound(named soundName: String) {
        guard soundName != "None", !soundName.isEmpty else { return }
        activeSound?.stop()
        if let template = NSSound(named: NSSound.Name(soundName)),
           let copy = template.copy() as? NSSound {
            activeSound = copy
            copy.play()
        }
    }

    public func playTick() {
        if let template = NSSound(named: NSSound.Name("Tink")),
           let copy = template.copy() as? NSSound {
            copy.volume = 0.15
            copy.play()
        }
    }

    public func notifyCompletion(title: String, body: String, soundName: String) {
        playSound(named: soundName)

        // Guard against UNUserNotificationCenter throwing NSInternalInconsistencyException
        // when running unbundled via `swift run` or `swift test`.
        guard Bundle.main.bundleIdentifier != nil,
              Bundle.main.bundleURL.pathExtension == "app" else {
            return
        }

        let center = UNUserNotificationCenter.current()
        let sendNotification = {
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body

            let request = UNNotificationRequest(
                identifier: UUID().uuidString,
                content: content,
                trigger: nil
            )
            center.add(request)
        }

        if !hasRequestedNotificationAuth {
            hasRequestedNotificationAuth = true
            center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                if granted {
                    sendNotification()
                }
            }
        } else {
            sendNotification()
        }
    }
}
