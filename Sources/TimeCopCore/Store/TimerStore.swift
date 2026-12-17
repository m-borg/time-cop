import AppKit
import Foundation
import Observation

public struct CompletionAlert: Equatable, Sendable {
    public let title: String
    public let body: String
    public let primaryActionTitle: String
    public let isSystemAudioMuted: Bool
    public let mode: TimerMode
    public let phase: PomodoroPhase

    public init(
        title: String,
        body: String,
        primaryActionTitle: String,
        isSystemAudioMuted: Bool,
        mode: TimerMode,
        phase: PomodoroPhase
    ) {
        self.title = title
        self.body = body
        self.primaryActionTitle = primaryActionTitle
        self.isSystemAudioMuted = isSystemAudioMuted
        self.mode = mode
        self.phase = phase
    }
}

@MainActor
@Observable
public final class TimerStore {
    public var settings: AppSettings {
        didSet {
            if oldValue != settings {
                if runState == .idle {
                    syncIdleDurationToCurrentMode()
                } else if runState == .running,
                          oldValue.menuBarTimeFormat != settings.menuBarTimeFormat ||
                          oldValue.tickingEnabled != settings.tickingEnabled {
                    scheduleNextTick(now: Date())
                }
                persist()
                onStateChange?()
            }
        }
    }

    public var mode: TimerMode
    public var pomodoroPhase: PomodoroPhase
    public var runState: TimerRunState = .idle
    public var totalDurationSeconds: Int
    public var remainingSeconds: Int
    public var completedFocusInCycle: Int
    public var tasks: [TaskItem]
    public var selectedTaskId: UUID?
    public var draftTaskName: String
    public var sessions: [FocusSessionRecord]
    public var activeTab: PopoverTab = .timer
    public var activeCompletionAlert: CompletionAlert?
    public var isPinned: Bool = false {
        didSet { onStateChange?() }
    }

    @ObservationIgnored public var onStateChange: (() -> Void)?
    @ObservationIgnored public var onCompletionAlert: ((CompletionAlert?) -> Void)?

    private final class ResourceHandles: @unchecked Sendable {
        var timer: Timer?
        var wakeObserver: NSObjectProtocol?
    }

    @ObservationIgnored private var targetEndDate: Date?
    @ObservationIgnored nonisolated private let handles = ResourceHandles()
    @ObservationIgnored private let persistence: PersistenceService
    @ObservationIgnored private let notifier: SoundNotifying
    @ObservationIgnored public private(set) var isPopoverVisible: Bool = true
    @ObservationIgnored private var lastTickSoundSecond: Int?

    private static let endTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    public init(
        persistence: PersistenceService = PersistenceService(),
        notifier: SoundNotifying = NotificationSoundService()
    ) {
        self.persistence = persistence
        self.notifier = notifier

        let saved = persistence.load() ?? PersistedState()
        let initialSeconds = Self.configuredSeconds(
            mode: saved.mode,
            phase: saved.pomodoroPhase,
            settings: saved.settings
        )

        self.settings = saved.settings
        self.mode = saved.mode
        self.pomodoroPhase = saved.pomodoroPhase
        self.completedFocusInCycle = saved.completedFocusInCycle
        self.tasks = saved.tasks
        self.selectedTaskId = saved.selectedTaskId
        self.draftTaskName = saved.draftTaskName
        self.sessions = saved.sessions
        self.totalDurationSeconds = initialSeconds
        self.remainingSeconds = initialSeconds

        self.handles.wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick(now: Date())
            }
        }
    }

    deinit {
        handles.timer?.invalidate()
        if let wakeObserver = handles.wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
    }

    // MARK: - Computed Properties

    public var selectedTask: TaskItem? {
        guard let selectedTaskId else { return nil }
        return tasks.first { $0.id == selectedTaskId }
    }

    public var activeTaskTitle: String? {
        if let selectedTask {
            return selectedTask.title
        }
        let trimmed = draftTaskName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    public var currentPhaseTitle: String {
        switch mode {
        case .pomodoro:
            return pomodoroPhase.label.uppercased()
        case .general:
            return "TIMER"
        }
    }

    public var progress: Double {
        guard totalDurationSeconds > 0 else { return 0 }
        return min(1.0, max(0.0, Double(remainingSeconds) / Double(totalDurationSeconds)))
    }

    public var isAtFullDuration: Bool {
        remainingSeconds == totalDurationSeconds && runState == .idle
    }

    public var formattedTime: String {
        Self.formatSeconds(remainingSeconds)
    }

    public static func formatSeconds(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        let secs = clamped % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    public func todayCompletedCount(now: Date = Date(), calendar: Calendar = .current) -> Int {
        sessions.filter { calendar.isDate($0.completedAt, inSameDayAs: now) }.count
    }

    public func todayFocusedMinutes(now: Date = Date(), calendar: Calendar = .current) -> Int {
        let totalSecs = sessions
            .filter { calendar.isDate($0.completedAt, inSameDayAs: now) }
            .reduce(0) { $0 + $1.durationSeconds }
        return totalSecs / 60
    }

    public func estimatedEndTimeString(now: Date = Date()) -> String? {
        guard runState == .running else { return nil }
        let endDate = targetEndDate ?? now.addingTimeInterval(TimeInterval(remainingSeconds))
        return "Ends at \(Self.endTimeFormatter.string(from: endDate))"
    }

    public func liveRemainingSeconds(now: Date = Date()) -> Int {
        guard runState == .running, let targetEndDate else {
            return remainingSeconds
        }
        return max(0, Int(ceil(targetEndDate.timeIntervalSince(now))))
    }

    public func liveProgress(now: Date = Date()) -> Double {
        guard totalDurationSeconds > 0 else { return 0 }
        return min(1.0, max(0.0, Double(liveRemainingSeconds(now: now)) / Double(totalDurationSeconds)))
    }

    public static func parseDurationInput(_ raw: String) -> Int? {
        let trimmed = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: ",", with: ".")
        guard !trimmed.isEmpty else { return nil }

        // Colon formats: MM:SS or H:MM:SS
        if trimmed.contains(":") {
            let parts = trimmed.split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count == 2 || parts.count == 3 else { return nil }
            let nums = parts.compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            guard nums.count == parts.count, nums.allSatisfy({ $0 >= 0 }) else { return nil }
            let total: Int
            if nums.count == 2 {
                total = nums[0] * 60 + nums[1]
            } else {
                total = nums[0] * 3600 + nums[1] * 60 + nums[2]
            }
            guard total > 0 else { return nil }
            return min(12 * 3600, total)
        }

        // Plain numeric value -> minutes (supports integers and decimals like "1.5" = 90s)
        if let plainMinutes = Double(trimmed) {
            let total = Int(round(plainMinutes * 60.0))
            guard total > 0 else { return nil }
            return min(12 * 3600, total)
        }

        // Unit formats like "45s", "15m", "1h30m", "2m 30s"
        let pattern = #"(\d+(?:\.\d+)?)\s*(h|hr|hrs|hour|hours|m|min|mins|minute|minutes|s|sec|secs|second|seconds)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(trimmed.startIndex..., in: trimmed)
        let matches = regex.matches(in: trimmed, range: range)
        guard !matches.isEmpty else { return nil }

        // Verify no stray garbage characters outside matched unit tokens and whitespace
        var coveredLength = 0
        var totalSeconds = 0.0
        for match in matches {
            coveredLength += match.range.length
            guard let valRange = Range(match.range(at: 1), in: trimmed),
                  let unitRange = Range(match.range(at: 2), in: trimmed),
                  let val = Double(trimmed[valRange]) else { continue }
            let unit = trimmed[unitRange]
            if unit.hasPrefix("h") {
                totalSeconds += val * 3600.0
            } else if unit.hasPrefix("m") {
                totalSeconds += val * 60.0
            } else {
                totalSeconds += val
            }
        }
        let nonWhitespaceCount = trimmed.filter { !$0.isWhitespace }.count
        let matchedNonWhitespace = matches.reduce(0) { acc, m in
            guard let r = Range(m.range, in: trimmed) else { return acc }
            return acc + trimmed[r].filter { !$0.isWhitespace }.count
        }
        guard matchedNonWhitespace == nonWhitespaceCount, coveredLength > 0 else { return nil }

        let rounded = Int(round(totalSeconds))
        guard rounded > 0 else { return nil }
        return min(12 * 3600, rounded)
    }

    public func liveMenuBarTitle(now: Date = Date()) -> String {
        guard runState != .idle else { return "" }
        switch settings.menuBarTimeFormat {
        case .iconOnly:
            return ""
        case .minutesAndSeconds:
            return "\(Self.formatSeconds(liveRemainingSeconds(now: now))) "
        case .minutesOnly:
            let secs = liveRemainingSeconds(now: now)
            return secs > 0 ? "\(max(1, Int(ceil(Double(secs) / 60.0))))m " : "0m "
        }
    }

    public func setPopoverVisible(_ visible: Bool, now: Date = Date()) {
        guard isPopoverVisible != visible else { return }
        isPopoverVisible = visible
        if visible && runState == .running {
            let live = liveRemainingSeconds(now: now)
            if live <= 0 {
                remainingSeconds = 0
                completeCurrentInterval(now: now)
                return
            }
            if remainingSeconds != live {
                remainingSeconds = live
            }
        }
        if runState == .running {
            scheduleNextTick(now: now)
        }
    }

    // MARK: - Timer Controls

    public func toggleStartPause(now: Date = Date()) {
        switch runState {
        case .running:
            pause(now: now)
        case .idle, .paused:
            start(now: now)
        }
    }

    public func start(now: Date = Date(), clearAlert: Bool = true) {
        guard runState != .running else { return }

        if clearAlert {
            dismissCompletionAlert()
        }

        if remainingSeconds <= 0 {
            syncIdleDurationToCurrentMode()
        }

        // Auto-create/select task from draft text if user typed one directly in the main popover.
        if selectedTaskId == nil {
            commitDraftTaskIfPresent()
        }

        lastTickSoundSecond = remainingSeconds
        targetEndDate = now.addingTimeInterval(TimeInterval(remainingSeconds))
        runState = .running
        scheduleNextTick(now: now)
        persist()
        onStateChange?()
    }

    public func pause(now: Date = Date()) {
        guard runState == .running else { return }
        dismissCompletionAlert()
        remainingSeconds = liveRemainingSeconds(now: now)
        self.targetEndDate = nil
        self.lastTickSoundSecond = nil
        stopTimerLoop()
        runState = .paused
        persist()
        onStateChange?()
    }

    public func reset() {
        dismissCompletionAlert()
        stopTimerLoop()
        targetEndDate = nil
        lastTickSoundSecond = nil
        runState = .idle
        syncIdleDurationToCurrentMode()
        persist()
        onStateChange?()
    }

    public func addMinutes(_ minutes: Int, now: Date = Date()) {
        let deltaSeconds = minutes * 60
        let baseRemaining = runState == .running ? liveRemainingSeconds(now: now) : remainingSeconds
        let updatedRemaining = max(60, baseRemaining + deltaSeconds)
        remainingSeconds = updatedRemaining
        totalDurationSeconds = max(totalDurationSeconds, updatedRemaining)

        if runState == .running {
            targetEndDate = now.addingTimeInterval(TimeInterval(updatedRemaining))
            lastTickSoundSecond = updatedRemaining
            scheduleNextTick(now: now)
        } else if mode == .general && runState == .idle {
            settings.generalTimerMinutes = min(120, max(1, updatedRemaining / 60))
            totalDurationSeconds = updatedRemaining
        }

        persist()
        onStateChange?()
    }

    public func scrubProgress(_ fraction: Double, now: Date = Date()) {
        let clamped = min(1.0, max(0.0, fraction))
        if mode == .general && runState == .idle {
            let mins = max(1, min(60, Int(round(clamped * 60.0))))
            settings.generalTimerMinutes = mins
            totalDurationSeconds = mins * 60
            remainingSeconds = mins * 60
        } else {
            let totalMinutes = max(1, totalDurationSeconds / 60)
            let snappedMinutes = max(1, min(totalMinutes, Int(round(clamped * Double(totalMinutes)))))
            remainingSeconds = min(totalDurationSeconds, snappedMinutes * 60)
            if runState == .running {
                targetEndDate = now.addingTimeInterval(TimeInterval(remainingSeconds))
                lastTickSoundSecond = remainingSeconds
                scheduleNextTick(now: now)
            }
        }
        onStateChange?()
    }

    public func setGeneralPreset(minutes: Int) {
        let clamped = min(120, max(1, minutes))
        dismissCompletionAlert()
        stopTimerLoop()
        targetEndDate = nil
        lastTickSoundSecond = nil
        runState = .idle
        mode = .general
        settings.generalTimerMinutes = clamped
        totalDurationSeconds = clamped * 60
        remainingSeconds = clamped * 60
        persist()
        onStateChange?()
    }

    public func setCustomDuration(seconds: Int, startImmediately: Bool = false, now: Date = Date()) {
        let clamped = max(1, min(12 * 3600, seconds))
        dismissCompletionAlert()
        stopTimerLoop()
        targetEndDate = nil
        lastTickSoundSecond = nil
        runState = .idle
        totalDurationSeconds = clamped
        remainingSeconds = clamped
        if mode == .general, clamped % 60 == 0, (1...120).contains(clamped / 60) {
            settings.generalTimerMinutes = clamped / 60
        }
        if startImmediately {
            start(now: now)
        } else {
            persist()
            onStateChange?()
        }
    }

    public func switchMode(_ newMode: TimerMode) {
        guard mode != newMode else { return }
        stopTimerLoop()
        targetEndDate = nil
        lastTickSoundSecond = nil
        runState = .idle
        mode = newMode
        syncIdleDurationToCurrentMode()
        persist()
        onStateChange?()
    }

    public func selectPomodoroPhase(_ phase: PomodoroPhase) {
        stopTimerLoop()
        targetEndDate = nil
        lastTickSoundSecond = nil
        runState = .idle
        mode = .pomodoro
        pomodoroPhase = phase
        syncIdleDurationToCurrentMode()
        persist()
        onStateChange?()
    }

    public func skipPomodoroPhase(now: Date = Date()) {
        guard mode == .pomodoro else { return }
        stopTimerLoop()
        targetEndDate = nil
        lastTickSoundSecond = nil
        runState = .idle
        advancePomodoroPhase(incrementCycle: false)
        syncIdleDurationToCurrentMode()
        persist()
        onStateChange?()
    }

    public func tick(now: Date = Date()) {
        guard runState == .running, targetEndDate != nil else { return }
        let newRemaining = liveRemainingSeconds(now: now)

        if settings.tickingEnabled,
           (mode == .general || pomodoroPhase == .focus),
           newRemaining > 0,
           newRemaining != lastTickSoundSecond {
            lastTickSoundSecond = newRemaining
            notifier.playTick()
        }

        if newRemaining <= 0 {
            remainingSeconds = 0
            completeCurrentInterval(now: now)
        } else {
            if isPopoverVisible && remainingSeconds != newRemaining {
                remainingSeconds = newRemaining
            }
            onStateChange?()
            scheduleNextTick(now: now)
        }
    }

    // MARK: - Task Management

    public func commitDraftTaskIfPresent() {
        let trimmed = draftTaskName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if let existing = tasks.first(where: {
            !$0.isCompleted && $0.title.compare(trimmed, options: .caseInsensitive) == .orderedSame
        }) {
            selectedTaskId = existing.id
            draftTaskName = ""
            persist()
            onStateChange?()
            return
        }

        let newTask = TaskItem(title: trimmed)
        tasks.insert(newTask, at: 0)
        selectedTaskId = newTask.id
        draftTaskName = ""
        persist()
        onStateChange?()
    }

    @discardableResult
    public func addTask(title: String, estimatedIntervals: Int = 1) -> TaskItem? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let item = TaskItem(title: trimmed, estimatedIntervals: estimatedIntervals)
        tasks.insert(item, at: 0)
        if selectedTaskId == nil {
            selectedTaskId = item.id
        }
        persist()
        onStateChange?()
        return item
    }

    public func selectTask(_ id: UUID?) {
        selectedTaskId = id
        if id != nil {
            draftTaskName = ""
        }
        persist()
        onStateChange?()
    }

    public func updateSelectedTaskTitle(_ title: String) {
        guard let selectedTaskId,
              let idx = tasks.firstIndex(where: { $0.id == selectedTaskId }) else {
            draftTaskName = title
            return
        }
        tasks[idx].title = title
        persist()
        onStateChange?()
    }

    public func toggleTaskCompleted(_ id: UUID) {
        guard let idx = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[idx].isCompleted.toggle()
        if tasks[idx].isCompleted && selectedTaskId == id {
            selectedTaskId = tasks.first(where: { !$0.isCompleted && $0.id != id })?.id
        }
        persist()
        onStateChange?()
    }

    public func deleteTask(_ id: UUID) {
        tasks.removeAll { $0.id == id }
        if selectedTaskId == id {
            selectedTaskId = nil
        }
        persist()
        onStateChange?()
    }

    public func clearCompletedTasks() {
        tasks.removeAll { $0.isCompleted }
        if let selectedTaskId, !tasks.contains(where: { $0.id == selectedTaskId }) {
            self.selectedTaskId = nil
        }
        persist()
        onStateChange?()
    }

    public func resetTodaySessions(now: Date = Date(), calendar: Calendar = .current) {
        sessions.removeAll { calendar.isDate($0.completedAt, inSameDayAs: now) }
        completedFocusInCycle = 0
        persist()
        onStateChange?()
    }

    public func previewSound(_ soundName: String) {
        notifier.playSound(named: soundName)
    }

    public func testAlarm() {
        notifier.playAlarm(named: settings.soundName, repeatUntilDismissed: false)
    }

    public var isSystemAudioMuted: Bool {
        notifier.isSystemAudioMuted()
    }

    public func dismissCompletionAlert() {
        notifier.stopAlarm()
        if activeCompletionAlert != nil {
            activeCompletionAlert = nil
            onCompletionAlert?(nil)
        }
    }

    // MARK: - Private Helpers

    private func completeCurrentInterval(now: Date) {
        stopTimerLoop()
        targetEndDate = nil
        runState = .idle

        let elapsed = max(60, totalDurationSeconds)
        let muted = notifier.isSystemAudioMuted()
        let title: String
        let body: String
        let primaryAction: String

        switch mode {
        case .pomodoro:
            if pomodoroPhase == .focus {
                recordCompletedSession(at: now, durationSeconds: elapsed, mode: .pomodoro)
                advancePomodoroPhase(incrementCycle: true)

                title = "Focus Complete!"
                if pomodoroPhase == .longBreak {
                    body = "Awesome streak! Time for a long break."
                    primaryAction = "Start Long Break"
                } else {
                    body = "Nice work! Take a short break."
                    primaryAction = "Start Break"
                }

                notifier.notifyCompletion(
                    title: title,
                    body: body,
                    soundName: settings.soundName,
                    repeatUntilDismissed: settings.repeatAlarmUntilDismissed
                )

                syncIdleDurationToCurrentMode()
                if settings.autoStartBreaks {
                    start(now: now, clearAlert: false)
                }
            } else {
                pomodoroPhase = .focus
                title = "Break Finished"
                body = "Ready for the next focus session?"
                primaryAction = "Start Focus"

                notifier.notifyCompletion(
                    title: title,
                    body: body,
                    soundName: settings.soundName,
                    repeatUntilDismissed: settings.repeatAlarmUntilDismissed
                )
                syncIdleDurationToCurrentMode()
                if settings.autoStartFocus {
                    start(now: now, clearAlert: false)
                }
            }

        case .general:
            let taskTitle = activeTaskTitle
            recordCompletedSession(at: now, durationSeconds: elapsed, mode: .general)
            syncIdleDurationToCurrentMode()
            title = "Timer Finished!"
            body = taskTitle.map { "Completed timer for \($0)" } ?? "Your timer has finished."
            primaryAction = "Start Again"
            notifier.notifyCompletion(
                title: title,
                body: body,
                soundName: settings.soundName,
                repeatUntilDismissed: settings.repeatAlarmUntilDismissed
            )
        }

        if settings.showCompletionBanner {
            let alert = CompletionAlert(
                title: title,
                body: body,
                primaryActionTitle: primaryAction,
                isSystemAudioMuted: muted,
                mode: mode,
                phase: pomodoroPhase
            )
            activeCompletionAlert = alert
            onCompletionAlert?(alert)
        }

        persist()
        onStateChange?()
    }

    private func recordCompletedSession(at date: Date, durationSeconds: Int, mode: TimerMode) {
        let taskTitle = activeTaskTitle
        let record = FocusSessionRecord(
            completedAt: date,
            durationSeconds: durationSeconds,
            mode: mode,
            taskId: selectedTaskId,
            taskTitle: taskTitle
        )
        sessions.append(record)

        if let selectedTaskId, let idx = tasks.firstIndex(where: { $0.id == selectedTaskId }) {
            tasks[idx].completedIntervals += 1
            tasks[idx].totalFocusedSeconds += durationSeconds
        }
    }

    private func advancePomodoroPhase(incrementCycle: Bool) {
        switch pomodoroPhase {
        case .focus:
            if incrementCycle {
                completedFocusInCycle += 1
                if completedFocusInCycle >= settings.intervalsBeforeLongBreak {
                    completedFocusInCycle = 0
                    pomodoroPhase = .longBreak
                } else {
                    pomodoroPhase = .shortBreak
                }
            } else {
                let nextIsLong = (completedFocusInCycle + 1) >= settings.intervalsBeforeLongBreak
                if nextIsLong {
                    completedFocusInCycle = 0
                    pomodoroPhase = .longBreak
                } else {
                    pomodoroPhase = .shortBreak
                }
            }
        case .shortBreak, .longBreak:
            pomodoroPhase = .focus
        }
    }

    private func syncIdleDurationToCurrentMode() {
        let seconds = Self.configuredSeconds(mode: mode, phase: pomodoroPhase, settings: settings)
        totalDurationSeconds = seconds
        remainingSeconds = seconds
    }

    private static func configuredSeconds(
        mode: TimerMode,
        phase: PomodoroPhase,
        settings: AppSettings
    ) -> Int {
        switch mode {
        case .pomodoro:
            switch phase {
            case .focus: return settings.focusMinutes * 60
            case .shortBreak: return settings.shortBreakMinutes * 60
            case .longBreak: return settings.longBreakMinutes * 60
            }
        case .general:
            return settings.generalTimerMinutes * 60
        }
    }

    private func scheduleNextTick(now: Date = Date()) {
        stopTimerLoop()
        guard runState == .running, let targetEndDate else { return }

        let exactRemaining = targetEndDate.timeIntervalSince(now)
        if exactRemaining <= 0 {
            completeCurrentInterval(now: now)
            return
        }

        let needsPerSecondWakeup = isPopoverVisible
            || (settings.tickingEnabled && (mode == .general || pomodoroPhase == .focus))
            || settings.menuBarTimeFormat == .minutesAndSeconds

        let delay: TimeInterval
        let tolerance: TimeInterval

        if needsPerSecondWakeup {
            let frac = exactRemaining - floor(exactRemaining)
            delay = max(0.02, (frac > 0.005 ? frac : 1.0) + 0.005)
            tolerance = isPopoverVisible ? 0.03 : 0.15
        } else if settings.menuBarTimeFormat == .minutesOnly {
            let remMod60 = exactRemaining.truncatingRemainder(dividingBy: 60.0)
            let toNextMinute = (remMod60 > 0.01 ? remMod60 : 60.0) + 0.02
            delay = min(exactRemaining + 0.01, max(1.0, toNextMinute))
            tolerance = delay >= exactRemaining ? 0.05 : min(1.0, delay * 0.15)
        } else {
            // Icon-only mode with popover closed: sleep all the way until completion!
            delay = exactRemaining + 0.01
            tolerance = 0.05
        }

        let t = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick(now: Date())
            }
        }
        t.tolerance = tolerance
        RunLoop.main.add(t, forMode: .common)
        self.handles.timer = t
    }

    private func stopTimerLoop() {
        handles.timer?.invalidate()
        handles.timer = nil
    }

    private func persist() {
        let snapshot = PersistedState(
            settings: settings,
            mode: mode,
            pomodoroPhase: pomodoroPhase,
            completedFocusInCycle: completedFocusInCycle,
            tasks: tasks,
            selectedTaskId: selectedTaskId,
            draftTaskName: draftTaskName,
            sessions: sessions
        )
        persistence.save(snapshot)
    }
}
