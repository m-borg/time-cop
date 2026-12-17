import Foundation

public struct TaskItem: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var estimatedIntervals: Int
    public var completedIntervals: Int
    public var totalFocusedSeconds: Int
    public var isCompleted: Bool
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        estimatedIntervals: Int = 1,
        completedIntervals: Int = 0,
        totalFocusedSeconds: Int = 0,
        isCompleted: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.estimatedIntervals = max(1, estimatedIntervals)
        self.completedIntervals = max(0, completedIntervals)
        self.totalFocusedSeconds = max(0, totalFocusedSeconds)
        self.isCompleted = isCompleted
        self.createdAt = createdAt
    }
}

public struct FocusSessionRecord: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var completedAt: Date
    public var durationSeconds: Int
    public var mode: TimerMode
    public var taskId: UUID?
    public var taskTitle: String?

    public init(
        id: UUID = UUID(),
        completedAt: Date = Date(),
        durationSeconds: Int,
        mode: TimerMode,
        taskId: UUID? = nil,
        taskTitle: String? = nil
    ) {
        self.id = id
        self.completedAt = completedAt
        self.durationSeconds = durationSeconds
        self.mode = mode
        self.taskId = taskId
        self.taskTitle = taskTitle
    }
}
