import Foundation

public enum MenuBarTimeFormat: String, Codable, CaseIterable, Sendable {
    case minutesAndSeconds
    case minutesOnly
    case iconOnly

    public var label: String {
        switch self {
        case .minutesAndSeconds: return "24:59 (Seconds)"
        case .minutesOnly: return "25m (Ultra-Low Power)"
        case .iconOnly: return "Icon Only (Ultra-Low Power)"
        }
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public static let availableSounds: [String] = [
        "Alarm Beep", "Loud Chime", "Sonar Pulse",
        "Hero", "Glass", "Ping", "Submarine", "Bottle", "Purr", "Tink", "None"
    ]

    public var focusMinutes: Int
    public var shortBreakMinutes: Int
    public var longBreakMinutes: Int
    public var intervalsBeforeLongBreak: Int
    public var dailyGoalIntervals: Int
    public var generalTimerMinutes: Int
    public var autoStartBreaks: Bool
    public var autoStartFocus: Bool
    public var menuBarTimeFormat: MenuBarTimeFormat
    public var soundName: String
    public var repeatAlarmUntilDismissed: Bool
    public var showCompletionBanner: Bool
    public var tickingEnabled: Bool

    public var showTimeInMenuBar: Bool {
        get { menuBarTimeFormat != .iconOnly }
        set { menuBarTimeFormat = newValue ? .minutesAndSeconds : .iconOnly }
    }

    public init(
        focusMinutes: Int = 25,
        shortBreakMinutes: Int = 5,
        longBreakMinutes: Int = 15,
        intervalsBeforeLongBreak: Int = 4,
        dailyGoalIntervals: Int = 10,
        generalTimerMinutes: Int = 15,
        autoStartBreaks: Bool = false,
        autoStartFocus: Bool = false,
        menuBarTimeFormat: MenuBarTimeFormat = .minutesAndSeconds,
        soundName: String = "Alarm Beep",
        repeatAlarmUntilDismissed: Bool = false,
        showCompletionBanner: Bool = true,
        tickingEnabled: Bool = false
    ) {
        self.focusMinutes = min(120, max(1, focusMinutes))
        self.shortBreakMinutes = min(60, max(1, shortBreakMinutes))
        self.longBreakMinutes = min(60, max(1, longBreakMinutes))
        self.intervalsBeforeLongBreak = min(10, max(2, intervalsBeforeLongBreak))
        self.dailyGoalIntervals = min(30, max(1, dailyGoalIntervals))
        self.generalTimerMinutes = min(120, max(1, generalTimerMinutes))
        self.autoStartBreaks = autoStartBreaks
        self.autoStartFocus = autoStartFocus
        self.menuBarTimeFormat = menuBarTimeFormat
        self.soundName = soundName
        self.repeatAlarmUntilDismissed = repeatAlarmUntilDismissed
        self.showCompletionBanner = showCompletionBanner
        self.tickingEnabled = tickingEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case focusMinutes
        case shortBreakMinutes
        case longBreakMinutes
        case intervalsBeforeLongBreak
        case dailyGoalIntervals
        case generalTimerMinutes
        case autoStartBreaks
        case autoStartFocus
        case menuBarTimeFormat
        case showTimeInMenuBar
        case soundName
        case repeatAlarmUntilDismissed
        case showCompletionBanner
        case tickingEnabled
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let focus = try c.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? 25
        let shortBreak = try c.decodeIfPresent(Int.self, forKey: .shortBreakMinutes) ?? 5
        let longBreak = try c.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? 15
        let intervals = try c.decodeIfPresent(Int.self, forKey: .intervalsBeforeLongBreak) ?? 4
        let dailyGoal = try c.decodeIfPresent(Int.self, forKey: .dailyGoalIntervals) ?? 10
        let general = try c.decodeIfPresent(Int.self, forKey: .generalTimerMinutes) ?? 15
        let autoBreaks = try c.decodeIfPresent(Bool.self, forKey: .autoStartBreaks) ?? false
        let autoFocus = try c.decodeIfPresent(Bool.self, forKey: .autoStartFocus) ?? false
        let legacyShowTime = try c.decodeIfPresent(Bool.self, forKey: .showTimeInMenuBar)
        let format = try c.decodeIfPresent(MenuBarTimeFormat.self, forKey: .menuBarTimeFormat)
            ?? (legacyShowTime == false ? .iconOnly : .minutesAndSeconds)
        let sound = try c.decodeIfPresent(String.self, forKey: .soundName) ?? "Alarm Beep"
        let repeatAlarm = try c.decodeIfPresent(Bool.self, forKey: .repeatAlarmUntilDismissed) ?? false
        let showBanner = try c.decodeIfPresent(Bool.self, forKey: .showCompletionBanner) ?? true
        let ticking = try c.decodeIfPresent(Bool.self, forKey: .tickingEnabled) ?? false

        self.init(
            focusMinutes: focus,
            shortBreakMinutes: shortBreak,
            longBreakMinutes: longBreak,
            intervalsBeforeLongBreak: intervals,
            dailyGoalIntervals: dailyGoal,
            generalTimerMinutes: general,
            autoStartBreaks: autoBreaks,
            autoStartFocus: autoFocus,
            menuBarTimeFormat: format,
            soundName: sound,
            repeatAlarmUntilDismissed: repeatAlarm,
            showCompletionBanner: showBanner,
            tickingEnabled: ticking
        )
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(focusMinutes, forKey: .focusMinutes)
        try c.encode(shortBreakMinutes, forKey: .shortBreakMinutes)
        try c.encode(longBreakMinutes, forKey: .longBreakMinutes)
        try c.encode(intervalsBeforeLongBreak, forKey: .intervalsBeforeLongBreak)
        try c.encode(dailyGoalIntervals, forKey: .dailyGoalIntervals)
        try c.encode(generalTimerMinutes, forKey: .generalTimerMinutes)
        try c.encode(autoStartBreaks, forKey: .autoStartBreaks)
        try c.encode(autoStartFocus, forKey: .autoStartFocus)
        try c.encode(menuBarTimeFormat, forKey: .menuBarTimeFormat)
        try c.encode(showTimeInMenuBar, forKey: .showTimeInMenuBar)
        try c.encode(soundName, forKey: .soundName)
        try c.encode(repeatAlarmUntilDismissed, forKey: .repeatAlarmUntilDismissed)
        try c.encode(showCompletionBanner, forKey: .showCompletionBanner)
        try c.encode(tickingEnabled, forKey: .tickingEnabled)
    }
}

public struct PersistedState: Codable, Equatable, Sendable {
    public var settings: AppSettings
    public var mode: TimerMode
    public var pomodoroPhase: PomodoroPhase
    public var completedFocusInCycle: Int
    public var tasks: [TaskItem]
    public var selectedTaskId: UUID?
    public var draftTaskName: String
    public var sessions: [FocusSessionRecord]

    public init(
        settings: AppSettings = AppSettings(),
        mode: TimerMode = .pomodoro,
        pomodoroPhase: PomodoroPhase = .focus,
        completedFocusInCycle: Int = 0,
        tasks: [TaskItem] = [],
        selectedTaskId: UUID? = nil,
        draftTaskName: String = "",
        sessions: [FocusSessionRecord] = []
    ) {
        self.settings = settings
        self.mode = mode
        self.pomodoroPhase = pomodoroPhase
        self.completedFocusInCycle = completedFocusInCycle
        self.tasks = tasks
        self.selectedTaskId = selectedTaskId
        self.draftTaskName = draftTaskName
        self.sessions = sessions
    }
}
