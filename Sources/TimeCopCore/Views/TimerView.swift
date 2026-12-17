import SwiftUI

struct TimerView: View {
    @Bindable var store: TimerStore
    let isFloatingWindow: Bool

    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.dismiss) private var dismiss

    @State private var showTodayMinutes = false
    @FocusState private var isTaskFieldFocused: Bool

    @Namespace private var modeNamespace
    @Namespace private var chipNamespace

    private let generalPresets = [2, 5, 10, 15, 30, 45]

    private var accent: Color {
        TimeCopTheme.accentColor(for: store)
    }

    private var taskBinding: Binding<String> {
        Binding(
            get: {
                if let task = store.selectedTask {
                    return task.title
                }
                return store.draftTaskName
            },
            set: { newValue in
                if store.selectedTaskId != nil {
                    store.updateSelectedTaskTitle(newValue)
                } else {
                    store.draftTaskName = newValue
                }
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top Floating Liquid Glass Header
            GlassEffectContainer(spacing: 10) {
                HStack {
                    Color.clear
                        .frame(width: 28, height: 28)

                    Spacer()

                    HStack(spacing: 4) {
                        ForEach(TimerMode.allCases, id: \.self) { mode in
                            let isSelected = store.mode == mode
                            Button {
                                withAnimation(.bouncy(duration: 0.3)) {
                                    store.switchMode(mode)
                                }
                            } label: {
                                Text(mode.displayName)
                                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? TimeCopTheme.textPrimary : TimeCopTheme.textSecondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .modifier(
                                MorphingGlassPillModifier(
                                    isActive: isSelected,
                                    accent: accent,
                                    id: "activeMode",
                                    namespace: modeNamespace
                                )
                            )
                            .interactiveCursor(.link, hoverScale: 1.03)
                        }
                    }
                    .padding(3)
                    .glassEffect(.clear, in: Capsule())

                    Spacer()

                    Button {
                        if isFloatingWindow {
                            dismissWindow(id: "floating-timer")
                        } else {
                            openWindow(id: "floating-timer")
                            dismiss()
                        }
                    } label: {
                        Image(systemName: isFloatingWindow ? "pin.fill" : "pin")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(isFloatingWindow ? accent : TimeCopTheme.textSecondary)
                            .frame(width: 28, height: 28)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(
                        isFloatingWindow ? .regular.tint(accent.opacity(0.32)).interactive() : .clear.interactive(),
                        in: Circle()
                    )
                    .interactiveCursor(.link, hoverScale: 1.07)
                    .help(isFloatingWindow ? "Close floating timer" : "Pop out floating timer")
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)

            // Floating Clear-Glass Task Pill
            HStack(spacing: 6) {
                Circle()
                    .fill(store.activeTaskTitle != nil ? accent : TimeCopTheme.textMuted.opacity(0.45))
                    .frame(width: 6, height: 6)
                    .shadow(color: store.activeTaskTitle != nil ? accent.opacity(0.6) : .clear, radius: 3)

                TextField("Enter task name...", text: taskBinding)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(TimeCopTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .focused($isTaskFieldFocused)
                    .onSubmit {
                        if store.selectedTaskId == nil {
                            store.commitDraftTaskIfPresent()
                        }
                        isTaskFieldFocused = false
                    }

                if store.selectedTaskId != nil {
                    Button {
                        store.selectTask(nil)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(TimeCopTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .interactiveCursor(.link, hoverScale: 1.1)
                    .help("Clear selected task")
                } else {
                    Color.clear.frame(width: 12, height: 12)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 34)
            .glassEffect(.clear.interactive(), in: Capsule())
            .pointerStyle(.horizontalText)
            .padding(.horizontal, 22)
            .padding(.top, 11)

            Spacer(minLength: 4)

            // Hero Liquid Glass Circular Dial
            CircularTimerDial(store: store)

            // Contextual Quick-Select Liquid Glass Bar
            GlassEffectContainer(spacing: 6) {
                Group {
                    if store.mode == .general {
                        HStack(spacing: 5) {
                            ForEach(generalPresets, id: \.self) { mins in
                                let isSelected = store.settings.generalTimerMinutes == mins && store.runState == .idle
                                Button {
                                    withAnimation(.bouncy(duration: 0.28)) {
                                        store.setGeneralPreset(minutes: mins)
                                    }
                                } label: {
                                    Text("\(mins)m")
                                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium, design: .rounded))
                                        .foregroundStyle(isSelected ? TimeCopTheme.textPrimary : TimeCopTheme.textSecondary)
                                        .padding(.horizontal, 8.5)
                                        .padding(.vertical, 4.5)
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .modifier(
                                    MorphingGlassChipModifier(
                                        isActive: isSelected,
                                        accent: accent,
                                        id: "activePreset",
                                        namespace: chipNamespace
                                    )
                                )
                                .interactiveCursor(.link, hoverScale: 1.05)
                            }
                        }
                    } else if store.runState != .idle {
                        HStack(spacing: 8) {
                            Button {
                                store.addMinutes(1)
                            } label: {
                                Label("+1m", systemImage: "plus.circle")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(TimeCopTheme.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4.5)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.clear.interactive(), in: Capsule())
                            .interactiveCursor(.link, hoverScale: 1.05)
                            .help("Extend current interval by 1 minute")

                            Button {
                                store.addMinutes(5)
                            } label: {
                                Label("+5m", systemImage: "plus.circle.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(TimeCopTheme.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4.5)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.tint(accent.opacity(0.24)).interactive(), in: Capsule())
                            .interactiveCursor(.link, hoverScale: 1.05)
                            .help("Extend current interval by 5 minutes")
                        }
                    } else {
                        HStack(spacing: 6) {
                            ForEach(PomodoroPhase.allCases, id: \.self) { phase in
                                let isSelected = store.pomodoroPhase == phase
                                Button {
                                    withAnimation(.bouncy(duration: 0.28)) {
                                        store.selectPomodoroPhase(phase)
                                    }
                                } label: {
                                    Text(phase.shortLabel)
                                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                                        .foregroundStyle(isSelected ? TimeCopTheme.textPrimary : TimeCopTheme.textSecondary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 4.5)
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .modifier(
                                    MorphingGlassChipModifier(
                                        isActive: isSelected,
                                        accent: accent,
                                        id: "activePhase",
                                        namespace: chipNamespace
                                    )
                                )
                                .interactiveCursor(.link, hoverScale: 1.05)
                            }
                        }
                    }
                }
            }
            .frame(height: 30)
            .padding(.top, 2)

            Spacer(minLength: 8)

            // Bottom Floating Liquid Glass Control Dock
            GlassEffectContainer(spacing: 12) {
                HStack {
                    Button {
                        store.activeTab = .tasks
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "checklist")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(TimeCopTheme.textPrimary)
                                .frame(width: 34, height: 34)
                                .contentShape(Circle())

                            if store.tasks.contains(where: { !$0.isCompleted }) {
                                Circle()
                                    .fill(accent)
                                    .frame(width: 6, height: 6)
                                    .shadow(color: accent.opacity(0.6), radius: 2)
                                    .offset(x: -5, y: 5)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .interactiveCursor(.link, hoverScale: 1.07)
                    .help("Tasks")

                    Spacer()

                    let todayCount = store.todayCompletedCount()
                    let goalReached = todayCount >= store.settings.dailyGoalIntervals
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            showTodayMinutes.toggle()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text("Today")
                                .foregroundStyle(TimeCopTheme.textSecondary)
                            if showTodayMinutes {
                                Text("\(store.todayFocusedMinutes())m focused")
                                    .foregroundStyle(accent)
                            } else {
                                Text("\(todayCount)/\(store.settings.dailyGoalIntervals)")
                                    .foregroundStyle(accent)
                            }
                        }
                        .font(.system(size: 12.5, weight: .medium))
                        .monospacedDigit()
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(
                        goalReached
                            ? .regular.tint(accent.opacity(0.32)).interactive()
                            : (todayCount > 0 ? .regular.tint(accent.opacity(0.14)).interactive() : .regular.interactive()),
                        in: Capsule()
                    )
                    .interactiveCursor(.link, hoverScale: 1.04)
                    .help("Click to toggle focused minutes")

                    Spacer()

                    Button {
                        store.activeTab = .settings
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(TimeCopTheme.textPrimary)
                            .frame(width: 34, height: 34)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .interactiveCursor(.link, hoverScale: 1.07)
                    .help("Settings")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
        }
    }
}

private struct MorphingGlassPillModifier: ViewModifier {
    let isActive: Bool
    let accent: Color
    let id: String
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        if isActive {
            content
                .glassEffect(.regular.tint(accent.opacity(0.28)).interactive(), in: Capsule())
                .glassEffectID(id, in: namespace)
        } else {
            content
        }
    }
}

private struct MorphingGlassChipModifier: ViewModifier {
    let isActive: Bool
    let accent: Color
    let id: String
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        if isActive {
            content
                .glassEffect(.regular.tint(accent.opacity(0.28)).interactive(), in: Capsule())
                .glassEffectID(id, in: namespace)
        } else {
            content
                .glassEffect(.clear.interactive(), in: Capsule())
        }
    }
}
