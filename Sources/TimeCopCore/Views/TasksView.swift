import SwiftUI

struct TasksView: View {
    @Bindable var store: TimerStore
    @State private var newTaskTitle = ""
    @State private var estimatedIntervals = 1
    @State private var hoveredTaskId: UUID?

    private var accent: Color {
        TimeCopTheme.accentColor(for: store)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Floating Liquid Glass Navigation Bar
            GlassEffectContainer(spacing: 8) {
                HStack {
                    Button {
                        store.activeTab = .timer
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .semibold))
                            Text("Timer")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(TimeCopTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Capsule())
                    .interactiveCursor(.link, hoverScale: 1.04)

                    Spacer()

                    Text("Tasks")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(TimeCopTheme.textPrimary)

                    Spacer()

                    if store.tasks.contains(where: \.isCompleted) {
                        Button("Clear Done") {
                            store.clearCompletedTasks()
                        }
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .interactiveCursor(.link, hoverScale: 1.04)
                    } else {
                        Color.clear.frame(width: 64, height: 28)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 10)

            // Quick-add row on clean translucent card (no stacked glass)
            HStack(spacing: 8) {
                TextField("New task...", text: $newTaskTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(TimeCopTheme.textPrimary)
                    .onSubmit(submitNewTask)

                HStack(spacing: 4) {
                    Button {
                        estimatedIntervals = max(1, estimatedIntervals - 1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 9, weight: .bold))
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .interactiveCursor(.link, hoverScale: 1.1)

                    Text("\(estimatedIntervals)")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                        .frame(minWidth: 14)

                    Button {
                        estimatedIntervals = min(20, estimatedIntervals + 1)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 9, weight: .bold))
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .interactiveCursor(.link, hoverScale: 1.1)
                }
                .foregroundStyle(TimeCopTheme.textSecondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(Capsule().fill(Color.primary.opacity(0.08)))
                .help("Estimated focus intervals")

                let canSubmit = !newTaskTitle.trimmingCharacters(in: .whitespaces).isEmpty
                Button(action: submitNewTask) {
                    Image(systemName: "plus")
                        .font(.system(size: 11.5, weight: .bold))
                }
                .buttonStyle(.glassProminent)
                .tint(accent)
                .controlSize(.small)
                .pointerStyle(canSubmit ? .link : .default)
                .disabled(!canSubmit)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .glassCardSurface(cornerRadius: 14)
            .padding(.horizontal, 14)
            .padding(.bottom, 8)

            // Task list (plain specular cards — never glass-on-glass)
            if store.tasks.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "checklist")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(TimeCopTheme.textMuted)
                    Text("No tasks yet")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TimeCopTheme.textSecondary)
                    Text("Break big work into small focus blocks.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(TimeCopTheme.textMuted)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(store.tasks) { task in
                            taskRow(task)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                }
            }
        }
    }

    @ViewBuilder
    private func taskRow(_ task: TaskItem) -> some View {
        let isSelected = store.selectedTaskId == task.id
        let isHovered = hoveredTaskId == task.id

        HStack(spacing: 9) {
            Button {
                store.toggleTaskCompleted(task.id)
            } label: {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15.5))
                    .foregroundStyle(task.isCompleted ? TimeCopTheme.shortBreakMint : TimeCopTheme.textSecondary)
            }
            .buttonStyle(.plain)
            .interactiveCursor(.link, hoverScale: 1.1)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(task.isCompleted ? TimeCopTheme.textMuted : TimeCopTheme.textPrimary)
                    .strikethrough(task.isCompleted, color: TimeCopTheme.textMuted)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text("\(task.completedIntervals)/\(task.estimatedIntervals) intervals")
                        .font(.system(size: 10.5))
                        .foregroundStyle(isSelected ? accent : TimeCopTheme.textMuted)

                    if task.totalFocusedSeconds >= 60 {
                        Text("• \(task.totalFocusedSeconds / 60)m")
                            .font(.system(size: 10.5))
                            .foregroundStyle(TimeCopTheme.textMuted)
                    }
                }
            }

            Spacer(minLength: 4)

            if !task.isCompleted {
                Button {
                    store.selectTask(task.id)
                    store.activeTab = .timer
                    if store.runState != .running {
                        store.start()
                    }
                } label: {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(isSelected ? accent : TimeCopTheme.textSecondary)
                }
                .buttonStyle(.plain)
                .interactiveCursor(.link, hoverScale: 1.1)
                .help("Focus on this task")
            }

            if isHovered {
                Button {
                    store.deleteTask(task.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12))
                        .foregroundStyle(TimeCopTheme.textMuted)
                }
                .buttonStyle(.plain)
                .interactiveCursor(.link, hoverScale: 1.1)
                .help("Delete task")
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8.5)
        .glassCardSurface(cornerRadius: 12, isHighlighted: isSelected, accent: accent)
        .contentShape(Rectangle())
        .pointerStyle(.link)
        .onTapGesture {
            store.selectTask(isSelected ? nil : task.id)
        }
        .onHover { hovering in
            hoveredTaskId = hovering ? task.id : (hoveredTaskId == task.id ? nil : hoveredTaskId)
        }
    }

    private func submitNewTask() {
        guard store.addTask(title: newTaskTitle, estimatedIntervals: estimatedIntervals) != nil else {
            return
        }
        newTaskTitle = ""
        estimatedIntervals = 1
    }
}
