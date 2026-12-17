import Foundation

public enum TimerMode: String, Codable, CaseIterable, Sendable {
    case pomodoro
    case general

    public var displayName: String {
        switch self {
        case .pomodoro: return "Pomodoro"
        case .general: return "Timer"
        }
    }
}

public enum PomodoroPhase: String, Codable, CaseIterable, Sendable {
    case focus
    case shortBreak
    case longBreak

    public var label: String {
        switch self {
        case .focus: return "Focus"
        case .shortBreak: return "Short Break"
        case .longBreak: return "Long Break"
        }
    }

    public var shortLabel: String {
        switch self {
        case .focus: return "Focus"
        case .shortBreak: return "Short"
        case .longBreak: return "Long"
        }
    }
}

public enum TimerRunState: String, Codable, Sendable {
    case idle
    case running
    case paused
}

public enum PopoverTab: Equatable, Sendable {
    case timer
    case tasks
    case settings
}
