import AppKit
import AudioToolbox
import AVFoundation
import CoreAudio
import Foundation
import UserNotifications

public protocol SoundNotifying {
    func notifyCompletion(title: String, body: String, soundName: String, repeatUntilDismissed: Bool)
    func playSound(named soundName: String)
    func playAlarm(named soundName: String, repeatUntilDismissed: Bool)
    func stopAlarm()
    func playTick()
    func isSystemAudioMuted() -> Bool
}

public final class NotificationSoundService: NSObject, SoundNotifying, UNUserNotificationCenterDelegate {
    private var activePlayer: AVAudioPlayer?
    private var fallbackSound: NSSound?
    private var synthesizedCache: [String: Data] = [:]
    private var hasConfiguredNotifications = false
    private var hasRequestedNotificationAuth = false

    public override init() {
        super.init()
    }

    public func playSound(named soundName: String) {
        playInternal(named: soundName, loops: 0)
    }

    public func playAlarm(named soundName: String, repeatUntilDismissed: Bool) {
        let loops = repeatUntilDismissed ? -1 : 2
        playInternal(named: soundName, loops: loops)
    }

    public func stopAlarm() {
        activePlayer?.stop()
        activePlayer = nil
        fallbackSound?.stop()
        fallbackSound = nil
    }

    public func playTick() {
        if let template = NSSound(named: NSSound.Name("Tink")),
           let copy = template.copy() as? NSSound {
            copy.volume = 0.15
            copy.play()
        }
    }

    public func isSystemAudioMuted() -> Bool {
        var defaultOutputDeviceID = AudioDeviceID(0)
        var propSize = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &propSize,
            &defaultOutputDeviceID
        ) == noErr,
        defaultOutputDeviceID != kAudioObjectUnknown else {
            return false
        }

        var muted: UInt32 = 0
        var muteSize = UInt32(MemoryLayout<UInt32>.size)
        var muteAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(defaultOutputDeviceID, &muteAddress),
           AudioObjectGetPropertyData(defaultOutputDeviceID, &muteAddress, 0, nil, &muteSize, &muted) == noErr,
           muted != 0 {
            return true
        }

        var volume: Float32 = 1.0
        var volSize = UInt32(MemoryLayout<Float32>.size)
        var volAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioObjectPropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(defaultOutputDeviceID, &volAddress),
           AudioObjectGetPropertyData(defaultOutputDeviceID, &volAddress, 0, nil, &volSize, &volume) == noErr,
           volume <= 0.01 {
            return true
        }

        return false
    }

    public func notifyCompletion(
        title: String,
        body: String,
        soundName: String,
        repeatUntilDismissed: Bool
    ) {
        playAlarm(named: soundName, repeatUntilDismissed: repeatUntilDismissed)

        // Guard against UNUserNotificationCenter throwing NSInternalInconsistencyException
        // when running unbundled via `swift run` or `swift test`.
        guard Bundle.main.bundleIdentifier != nil,
              Bundle.main.bundleURL.pathExtension == "app" else {
            return
        }

        let center = UNUserNotificationCenter.current()
        if !hasConfiguredNotifications {
            hasConfiguredNotifications = true
            center.delegate = self
        }

        let sendNotification = {
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default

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

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    // MARK: - Playback Engine

    private func playInternal(named soundName: String, loops: Int) {
        guard soundName != "None", !soundName.isEmpty else { return }
        stopAlarm()

        // 1. Built-in loud synthesized alarm tones
        if let wavData = synthesizedWAVData(for: soundName) {
            do {
                let player = try AVAudioPlayer(data: wavData)
                player.volume = 1.0
                player.numberOfLoops = loops
                player.prepareToPlay()
                if player.play() {
                    activePlayer = player
                    return
                }
            } catch {
                // Fall through to system sound fallback
            }
        }

        // 2. macOS system sound files loaded via AVAudioPlayer (supports full volume + looping)
        let systemSoundURL = URL(fileURLWithPath: "/System/Library/Sounds/\(soundName).aiff")
        if FileManager.default.fileExists(atPath: systemSoundURL.path) {
            do {
                let player = try AVAudioPlayer(contentsOf: systemSoundURL)
                player.volume = 1.0
                player.numberOfLoops = loops
                player.prepareToPlay()
                if player.play() {
                    activePlayer = player
                    return
                }
            } catch {
                // Fall through to NSSound fallback
            }
        }

        // 3. NSSound fallback
        if let template = NSSound(named: NSSound.Name(soundName)),
           let copy = template.copy() as? NSSound {
            copy.volume = 1.0
            copy.loops = loops < 0
            fallbackSound = copy
            copy.play()
        }
    }

    private func synthesizedWAVData(for soundName: String) -> Data? {
        if let cached = synthesizedCache[soundName] {
            return cached
        }
        guard let generated = Self.makeSynthesizedWAV(for: soundName) else {
            return nil
        }
        synthesizedCache[soundName] = generated
        return generated
    }

    /// Generates crisp, full-loudness 16-bit PCM WAV data for built-in alarm presets.
    public static func makeSynthesizedWAV(for soundName: String) -> Data? {
        let sampleRate = 44_100
        let samples: [Float]

        switch soundName {
        case "Alarm Beep":
            // Classic unmistakable digital timer double-beep (0.72s cycle)
            let duration = 0.72
            let totalSamples = Int(duration * Double(sampleRate))
            var buf = [Float](repeating: 0, count: totalSamples)
            let beeps: [(Double, Double)] = [(0.00, 0.13), (0.20, 0.33)]
            for i in 0..<totalSamples {
                let t = Double(i) / Double(sampleRate)
                for (start, end) in beeps where t >= start && t <= end {
                    let localT = t - start
                    let len = end - start
                    let attack = min(1.0, localT / 0.004)
                    let release = min(1.0, (len - localT) / 0.006)
                    let env = Float(attack * release)
                    let w1 = sin(2.0 * .pi * 960.0 * t)
                    let w2 = 0.45 * sin(2.0 * .pi * 1920.0 * t)
                    let w3 = 0.22 * sin(2.0 * .pi * 2880.0 * t)
                    buf[i] = max(-0.96, min(0.96, Float((w1 + w2 + w3) * 0.62) * env))
                }
            }
            samples = buf

        case "Loud Chime":
            // Bright resonant harmonic bell chord (C6-E6-G6-C7, 0.95s cycle)
            let duration = 0.95
            let totalSamples = Int(duration * Double(sampleRate))
            var buf = [Float](repeating: 0, count: totalSamples)
            let freqs = [1046.5, 1318.5, 1568.0, 2093.0]
            let amps = [0.42, 0.30, 0.24, 0.18]
            for i in 0..<totalSamples {
                let t = Double(i) / Double(sampleRate)
                let attack = min(1.0, t / 0.005)
                let decay = exp(-t * 3.8)
                let env = Float(attack * decay)
                var sum = 0.0
                for (idx, f) in freqs.enumerated() {
                    sum += amps[idx] * sin(2.0 * .pi * f * t)
                }
                buf[i] = max(-0.95, min(0.95, Float(sum) * env))
            }
            samples = buf

        case "Sonar Pulse":
            // Punchy two-step rising alarm pulse (0.85s cycle)
            let duration = 0.85
            let totalSamples = Int(duration * Double(sampleRate))
            var buf = [Float](repeating: 0, count: totalSamples)
            let pulses: [(Double, Double, Double)] = [
                (0.00, 0.18, 740.0),
                (0.22, 0.44, 1108.73)
            ]
            for i in 0..<totalSamples {
                let t = Double(i) / Double(sampleRate)
                for (start, end, freq) in pulses where t >= start && t <= end {
                    let localT = t - start
                    let len = end - start
                    let attack = min(1.0, localT / 0.005)
                    let decay = exp(-localT * 5.5) * min(1.0, (len - localT) / 0.01)
                    let env = Float(attack * decay)
                    let sig = sin(2.0 * .pi * freq * t) + 0.35 * sin(2.0 * .pi * freq * 2.0 * t)
                    buf[i] = max(-0.95, min(0.95, Float(sig * 0.72) * env))
                }
            }
            samples = buf

        default:
            return nil
        }

        return encodePCM16WAV(samples: samples, sampleRate: sampleRate)
    }

    private static func encodePCM16WAV(samples: [Float], sampleRate: Int) -> Data {
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate = UInt32(sampleRate) * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let blockAlign = numChannels * (bitsPerSample / 8)
        let dataSize = UInt32(samples.count * MemoryLayout<Int16>.size)
        let chunkSize = 36 + dataSize

        var data = Data(capacity: Int(44 + dataSize))
        data.append(contentsOf: "RIFF".utf8)
        appendLittleEndian(chunkSize, to: &data)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        appendLittleEndian(UInt32(16), to: &data)
        appendLittleEndian(UInt16(1), to: &data) // PCM
        appendLittleEndian(numChannels, to: &data)
        appendLittleEndian(UInt32(sampleRate), to: &data)
        appendLittleEndian(byteRate, to: &data)
        appendLittleEndian(blockAlign, to: &data)
        appendLittleEndian(bitsPerSample, to: &data)
        data.append(contentsOf: "data".utf8)
        appendLittleEndian(dataSize, to: &data)

        for sample in samples {
            let clamped = max(-1.0, min(1.0, sample))
            let intSample = Int16(clamped * Float(Int16.max))
            appendLittleEndian(intSample, to: &data)
        }
        return data
    }

    private static func appendLittleEndian<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }
}
