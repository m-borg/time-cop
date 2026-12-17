import Foundation
import XCTest
@testable import TimeCopCore

final class MockSoundNotifier: SoundNotifying {
    struct NotificationEvent: Equatable {
        let title: String
        let body: String
        let soundName: String
        let repeatUntilDismissed: Bool
    }

    var notifications: [NotificationEvent] = []
    var playedSounds: [String] = []
    var playedAlarms: [(String, Bool)] = []
    var stopAlarmCount: Int = 0
    var tickCount: Int = 0
    var muted: Bool = false

    func notifyCompletion(title: String, body: String, soundName: String, repeatUntilDismissed: Bool) {
        notifications.append(
            NotificationEvent(
                title: title,
                body: body,
                soundName: soundName,
                repeatUntilDismissed: repeatUntilDismissed
            )
        )
    }

    func playSound(named soundName: String) {
        playedSounds.append(soundName)
    }

    func playAlarm(named soundName: String, repeatUntilDismissed: Bool) {
        playedAlarms.append((soundName, repeatUntilDismissed))
    }

    func stopAlarm() {
        stopAlarmCount += 1
    }

    func playTick() {
        tickCount += 1
    }

    func isSystemAudioMuted() -> Bool {
        muted
    }
}

@MainActor
final class TimerStoreTests: XCTestCase {
    private var tempDir: URL!
    private var persistence: PersistenceService!
    private var notifier: MockSoundNotifier!

    override func setUp() async throws {
        try await super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TimeCopTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        persistence = PersistenceService(fileURL: tempDir.appendingPathComponent("state.json"))
        notifier = MockSoundNotifier()
    }

    override func tearDown() async throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        try await super.tearDown()
    }

    private func makeStore() -> TimerStore {
        TimerStore(persistence: persistence, notifier: notifier)
    }

    private func makeMorningDate() -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 9, minute: 0))!
    }

    func testInitialDefaultState() {
        let store = makeStore()
        XCTAssertEqual(store.mode, .pomodoro)
        XCTAssertEqual(store.pomodoroPhase, .focus)
        XCTAssertEqual(store.runState, .idle)
        XCTAssertEqual(store.totalDurationSeconds, 25 * 60)
        XCTAssertEqual(store.remainingSeconds, 25 * 60)
        XCTAssertEqual(store.formattedTime, "25:00")
        XCTAssertEqual(store.todayCompletedCount(), 0)
    }

    func testStartTickAndPause() {
        let store = makeStore()
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        store.start(now: t0)
        XCTAssertEqual(store.runState, .running)

        store.tick(now: t0.addingTimeInterval(95))
        XCTAssertEqual(store.remainingSeconds, 1500 - 95)
        XCTAssertEqual(store.formattedTime, "23:25")

        store.pause(now: t0.addingTimeInterval(100))
        XCTAssertEqual(store.runState, .paused)
        XCTAssertEqual(store.remainingSeconds, 1400)

        // Ticking while paused must not alter remainingSeconds
        store.tick(now: t0.addingTimeInterval(200))
        XCTAssertEqual(store.remainingSeconds, 1400)
    }

    func testPomodoroCycleAndLongBreak() {
        let store = makeStore()
        store.settings.focusMinutes = 25
        store.settings.shortBreakMinutes = 5
        store.settings.longBreakMinutes = 15
        store.settings.intervalsBeforeLongBreak = 4

        var now = makeMorningDate()

        // Complete 3 focus -> short break pairs
        for i in 1...3 {
            XCTAssertEqual(store.pomodoroPhase, .focus)
            store.start(now: now)
            now = now.addingTimeInterval(TimeInterval(25 * 60))
            store.tick(now: now)

            XCTAssertEqual(store.pomodoroPhase, .shortBreak)
            XCTAssertEqual(store.completedFocusInCycle, i)
            XCTAssertEqual(store.todayCompletedCount(now: now), i)

            store.start(now: now)
            now = now.addingTimeInterval(TimeInterval(5 * 60))
            store.tick(now: now)

            XCTAssertEqual(store.pomodoroPhase, .focus)
            XCTAssertEqual(store.todayCompletedCount(now: now), i)
        }

        // 4th focus completion should trigger long break and reset cycle counter
        store.start(now: now)
        now = now.addingTimeInterval(TimeInterval(25 * 60))
        store.tick(now: now)

        XCTAssertEqual(store.pomodoroPhase, .longBreak)
        XCTAssertEqual(store.completedFocusInCycle, 0)
        XCTAssertEqual(store.remainingSeconds, 15 * 60)
        XCTAssertEqual(store.todayCompletedCount(now: now), 4)

        // Completing long break returns to focus
        store.start(now: now)
        now = now.addingTimeInterval(TimeInterval(15 * 60))
        store.tick(now: now)

        XCTAssertEqual(store.pomodoroPhase, .focus)
        XCTAssertEqual(store.remainingSeconds, 25 * 60)
        XCTAssertEqual(store.todayCompletedCount(now: now), 4)
        XCTAssertEqual(notifier.notifications.count, 8)
    }

    func testAutoTaskCreationFromDraftName() {
        let store = makeStore()
        store.draftTaskName = "  Write project notes  "

        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        store.start(now: t0)

        XCTAssertEqual(store.tasks.count, 1)
        XCTAssertEqual(store.tasks.first?.title, "Write project notes")
        XCTAssertEqual(store.selectedTaskId, store.tasks.first?.id)
        XCTAssertEqual(store.draftTaskName, "")

        store.tick(now: t0.addingTimeInterval(TimeInterval(25 * 60)))

        XCTAssertEqual(store.tasks.first?.completedIntervals, 1)
        XCTAssertEqual(store.tasks.first?.totalFocusedSeconds, 25 * 60)
        XCTAssertEqual(store.sessions.first?.taskTitle, "Write project notes")
    }

    func testGeneralTimerModePresetsScrubAndExtend() {
        let store = makeStore()
        store.switchMode(.general)
        XCTAssertEqual(store.mode, .general)

        store.setGeneralPreset(minutes: 10)
        XCTAssertEqual(store.remainingSeconds, 10 * 60)
        XCTAssertEqual(store.settings.generalTimerMinutes, 10)

        // Scrubbing knob to 0.5 in idle general mode sets 30m (50% of 60m dial)
        store.scrubProgress(0.5)
        XCTAssertEqual(store.settings.generalTimerMinutes, 30)
        XCTAssertEqual(store.totalDurationSeconds, 30 * 60)
        XCTAssertEqual(store.remainingSeconds, 30 * 60)

        let t0 = makeMorningDate()
        store.start(now: t0)
        store.addMinutes(5, now: t0)
        XCTAssertEqual(store.remainingSeconds, 35 * 60)
        XCTAssertEqual(store.totalDurationSeconds, 35 * 60)

        store.tick(now: t0.addingTimeInterval(TimeInterval(35 * 60)))
        XCTAssertEqual(store.runState, .idle)
        XCTAssertEqual(store.todayCompletedCount(now: t0), 1)
        XCTAssertEqual(store.sessions.first?.mode, .general)
        XCTAssertEqual(store.remainingSeconds, 30 * 60)
    }

    func testPersistenceRoundTrip() {
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        do {
            let store = makeStore()
            store.settings.focusMinutes = 40
            store.settings.dailyGoalIntervals = 8
            store.switchMode(.general)
            store.setGeneralPreset(minutes: 20)
            let task = store.addTask(title: "Write docs", estimatedIntervals: 3)
            XCTAssertNotNil(task)
            store.start(now: t0)
            store.tick(now: t0.addingTimeInterval(TimeInterval(20 * 60)))
        }

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.settings.focusMinutes, 40)
        XCTAssertEqual(reloaded.settings.dailyGoalIntervals, 8)
        XCTAssertEqual(reloaded.mode, .general)
        XCTAssertEqual(reloaded.settings.generalTimerMinutes, 20)
        XCTAssertEqual(reloaded.tasks.count, 1)
        XCTAssertEqual(reloaded.tasks.first?.title, "Write docs")
        XCTAssertEqual(reloaded.tasks.first?.completedIntervals, 1)
        XCTAssertEqual(reloaded.sessions.count, 1)
    }

    func testHiddenPopoverSkipsObservableChurnAndSyncsOnOpen() {
        let store = makeStore()
        store.setPopoverVisible(false)

        let t0 = makeMorningDate()
        store.start(now: t0)
        XCTAssertEqual(store.remainingSeconds, 1500)

        // While hidden, tick() must not churn observable remainingSeconds for SwiftUI
        store.tick(now: t0.addingTimeInterval(95))
        XCTAssertEqual(store.remainingSeconds, 1500)
        XCTAssertEqual(store.liveRemainingSeconds(now: t0.addingTimeInterval(95)), 1405)

        // Opening popover syncs remainingSeconds immediately
        store.setPopoverVisible(true, now: t0.addingTimeInterval(95))
        XCTAssertEqual(store.remainingSeconds, 1405)

        // Closing again and advancing to completion still triggers completion cleanly
        store.setPopoverVisible(false, now: t0.addingTimeInterval(95))
        store.tick(now: t0.addingTimeInterval(1500))
        XCTAssertEqual(store.pomodoroPhase, .shortBreak)
        XCTAssertEqual(store.todayCompletedCount(now: t0.addingTimeInterval(1500)), 1)
    }

    func testLowPowerMenuBarFormats() {
        let store = makeStore()
        let t0 = Date().addingTimeInterval(100)
        store.start(now: t0)

        // 1500 - 55 = 1445s = 24m05s
        let t55 = t0.addingTimeInterval(55)
        store.settings.menuBarTimeFormat = .minutesAndSeconds
        XCTAssertEqual(store.liveMenuBarTitle(now: t55), "24:05 ")

        store.settings.menuBarTimeFormat = .minutesOnly
        XCTAssertEqual(store.liveMenuBarTitle(now: t55), "25m ")

        // 1500 - 1488 = 12s -> 1m
        XCTAssertEqual(store.liveMenuBarTitle(now: t0.addingTimeInterval(1488)), "1m ")

        store.settings.menuBarTimeFormat = .iconOnly
        XCTAssertEqual(store.liveMenuBarTitle(now: t55), "")
    }

    func testBackwardCompatibleSettingsDecoding() throws {
        let legacyJSON = """
        {
          "focusMinutes": 30,
          "shortBreakMinutes": 5,
          "longBreakMinutes": 15,
          "intervalsBeforeLongBreak": 4,
          "dailyGoalIntervals": 10,
          "generalTimerMinutes": 15,
          "autoStartBreaks": false,
          "autoStartFocus": false,
          "showTimeInMenuBar": false,
          "soundName": "Glass",
          "tickingEnabled": false
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyJSON)
        XCTAssertEqual(decoded.focusMinutes, 30)
        XCTAssertEqual(decoded.menuBarTimeFormat, .iconOnly)
        XCTAssertFalse(decoded.showTimeInMenuBar)
        XCTAssertTrue(decoded.showCompletionBanner)
        XCTAssertFalse(decoded.repeatAlarmUntilDismissed)
    }

    func testCompletionAlertAndAlarmStopOnDismissOrStart() {
        let store = makeStore()
        notifier.muted = true
        store.settings.repeatAlarmUntilDismissed = true

        var emittedAlerts: [CompletionAlert?] = []
        store.onCompletionAlert = { emittedAlerts.append($0) }

        let t0 = Date().addingTimeInterval(100)
        store.start(now: t0)
        store.tick(now: t0.addingTimeInterval(TimeInterval(25 * 60)))

        XCTAssertEqual(notifier.notifications.count, 1)
        XCTAssertEqual(notifier.notifications.first?.soundName, "Alarm Beep")
        XCTAssertEqual(notifier.notifications.first?.repeatUntilDismissed, true)
        XCTAssertEqual(store.activeCompletionAlert?.title, "Focus Complete!")
        XCTAssertEqual(store.activeCompletionAlert?.isSystemAudioMuted, true)
        XCTAssertEqual(emittedAlerts.count, 1)

        store.dismissCompletionAlert()
        XCTAssertNil(store.activeCompletionAlert)
        XCTAssertGreaterThanOrEqual(notifier.stopAlarmCount, 1)
        XCTAssertEqual(emittedAlerts.count, 2)
        XCTAssertNil(emittedAlerts.last ?? nil)
    }

    func testSynthesizedAlarmWavDataIsValid() {
        for preset in ["Alarm Beep", "Loud Chime", "Sonar Pulse"] {
            let wav = NotificationSoundService.makeSynthesizedWAV(for: preset)
            XCTAssertNotNil(wav, "Expected WAV data for \(preset)")
            if let wav {
                XCTAssertGreaterThan(wav.count, 10_000)
                XCTAssertEqual(String(data: wav.prefix(4), encoding: .ascii), "RIFF")
                XCTAssertEqual(String(data: wav.subdata(in: 8..<12), encoding: .ascii), "WAVE")
            }
        }
        XCTAssertNil(NotificationSoundService.makeSynthesizedWAV(for: "Glass"))
    }

    func testIdleMenuBarHidesTimeText() {
        let store = makeStore()
        XCTAssertEqual(store.runState, .idle)
        XCTAssertEqual(store.liveMenuBarTitle(), "")

        let t0 = Date().addingTimeInterval(100)
        store.start(now: t0)
        XCTAssertEqual(store.liveMenuBarTitle(now: t0), "25:00 ")

        store.pause(now: t0.addingTimeInterval(30))
        XCTAssertEqual(store.liveMenuBarTitle(now: t0.addingTimeInterval(30)), "24:30 ")

        store.reset()
        XCTAssertEqual(store.runState, .idle)
        XCTAssertEqual(store.liveMenuBarTitle(), "")
    }

    func testCustomDurationParsingAndStart() {
        XCTAssertEqual(TimerStore.parseDurationInput("12"), 12 * 60)
        XCTAssertEqual(TimerStore.parseDurationInput("1.5"), 90)
        XCTAssertEqual(TimerStore.parseDurationInput("12:30"), 12 * 60 + 30)
        XCTAssertEqual(TimerStore.parseDurationInput("0:45"), 45)
        XCTAssertEqual(TimerStore.parseDurationInput("1:15:00"), 4500)
        XCTAssertEqual(TimerStore.parseDurationInput("45s"), 45)
        XCTAssertEqual(TimerStore.parseDurationInput("1h 30m"), 5400)
        XCTAssertEqual(TimerStore.parseDurationInput("2m 15s"), 135)
        XCTAssertNil(TimerStore.parseDurationInput(""))
        XCTAssertNil(TimerStore.parseDurationInput("0"))
        XCTAssertNil(TimerStore.parseDurationInput("abc"))

        let store = makeStore()
        let t0 = Date().addingTimeInterval(100)
        store.setCustomDuration(seconds: 17 * 60 + 30, startImmediately: true, now: t0)
        XCTAssertEqual(store.runState, .running)
        XCTAssertEqual(store.totalDurationSeconds, 17 * 60 + 30)
        XCTAssertEqual(store.remainingSeconds, 17 * 60 + 30)
        XCTAssertEqual(store.formattedTime, "17:30")
    }
}
