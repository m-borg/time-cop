import SwiftUI

struct CircularTimerDial: View {
    @Bindable var store: TimerStore

    private let dialSize: CGFloat = 208
    private let lineWidth: CGFloat = 5.0
    private let knobSize: CGFloat = 20

    @State private var isDraggingKnob = false
    @State private var isHoveringKnob = false
    @State private var isEditingTime = false
    @State private var isHoveringTime = false
    @State private var timeInputText = ""
    @FocusState private var isTimeFieldFocused: Bool

    private var accent: Color {
        TimeCopTheme.accentColor(for: store)
    }

    private var secondaryAccent: Color {
        TimeCopTheme.secondaryAccentColor(for: store)
    }

    private var radius: CGFloat {
        dialSize / 2
    }

    private var knobAngle: Double {
        (store.progress * 2 * .pi) - (.pi / 2)
    }

    private var knobPosition: CGPoint {
        CGPoint(
            x: radius + radius * cos(knobAngle),
            y: radius + radius * sin(knobAngle)
        )
    }

    var body: some View {
        ZStack {
            // Satellite Liquid Glass controls around the upper ring corners
            GlassEffectContainer(spacing: 16) {
                ZStack {
                    // Upper-right: Reset
                    Button {
                        cancelEditingTime()
                        store.reset()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(store.isAtFullDuration ? TimeCopTheme.textMuted : TimeCopTheme.textPrimary)
                            .frame(width: 30, height: 30)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .interactiveCursor(.link, hoverScale: 1.08, enabled: !store.isAtFullDuration)
                    .opacity(store.isAtFullDuration ? 0.55 : 1.0)
                    .disabled(store.isAtFullDuration)
                    .help("Reset timer")
                    .offset(x: radius * 0.86 + 18, y: -radius * 0.86 - 6)

                    // Upper-left: Skip Phase (Pomodoro) or +5m (General)
                    if store.mode == .pomodoro {
                        Button {
                            cancelEditingTime()
                            store.skipPomodoroPhase()
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(TimeCopTheme.textPrimary)
                                .frame(width: 30, height: 30)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Circle())
                        .interactiveCursor(.link, hoverScale: 1.08)
                        .help("Skip to next phase")
                        .offset(x: -radius * 0.86 - 18, y: -radius * 0.86 - 6)
                    } else {
                        Button {
                            cancelEditingTime()
                            store.addMinutes(5)
                        } label: {
                            Text("+5m")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(TimeCopTheme.textPrimary)
                                .padding(.horizontal, 9)
                                .frame(height: 26)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .interactiveCursor(.link, hoverScale: 1.06)
                        .help("Add 5 minutes")
                        .offset(x: -radius * 0.86 - 18, y: -radius * 0.86 - 6)
                    }
                }
            }

            // Hero Dial
            ZStack {
                // Static 60-tick watchmaker crown rendered in a single pass
                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let outerR = (min(size.width, size.height) / 2) - 10
                    for i in 0..<60 {
                        let isMajor = i % 5 == 0
                        let angle = (Double(i) / 60.0) * 2.0 * .pi - (.pi / 2.0)
                        let innerR = outerR - (isMajor ? 5.5 : 2.8)
                        var path = Path()
                        path.move(to: CGPoint(
                            x: center.x + innerR * cos(angle),
                            y: center.y + innerR * sin(angle)
                        ))
                        path.addLine(to: CGPoint(
                            x: center.x + outerR * cos(angle),
                            y: center.y + outerR * sin(angle)
                        ))
                        context.stroke(
                            path,
                            with: .color(.primary.opacity(isMajor ? 0.22 : 0.08)),
                            lineWidth: isMajor ? 1.2 : 0.75
                        )
                    }
                }
                .allowsHitTesting(false)

                // Recessed bezel track + crisp specular rim
                Circle()
                    .stroke(Color.primary.opacity(0.10), lineWidth: 5.5)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
                    )
                    .allowsHitTesting(false)

                // Luminous chromatic bloom under the progress arc
                Circle()
                    .trim(from: 0, to: max(0.001, store.progress))
                    .stroke(
                        accent.opacity(0.36),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .blur(radius: 6)
                    .animation(isDraggingKnob ? nil : .linear(duration: 0.2), value: store.progress)
                    .allowsHitTesting(false)

                // Crisp gradient light-pipe progress arc
                Circle()
                    .trim(from: 0, to: max(0.001, store.progress))
                    .stroke(
                        AngularGradient(
                            colors: [accent, secondaryAccent, accent],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(isDraggingKnob ? nil : .linear(duration: 0.2), value: store.progress)
                    .allowsHitTesting(false)

                // Center phase pips, editable readout, ends-at caption, and Liquid Glass Play/Pause capsule
                VStack(spacing: 5) {
                    if store.mode == .pomodoro {
                        HStack(spacing: 6) {
                            Text(store.currentPhaseTitle)
                                .font(.system(size: 9.5, weight: .semibold))
                                .tracking(1.2)
                                .foregroundStyle(TimeCopTheme.textSecondary)

                            HStack(spacing: 3.5) {
                                ForEach(0..<store.settings.intervalsBeforeLongBreak, id: \.self) { index in
                                    let filled = index < store.completedFocusInCycle
                                    Circle()
                                        .fill(filled ? accent : Color.primary.opacity(0.18))
                                        .frame(width: 5, height: 5)
                                        .shadow(color: filled ? accent.opacity(0.55) : .clear, radius: 3)
                                }
                            }
                        }
                    } else {
                        Text(store.currentPhaseTitle)
                            .font(.system(size: 9.5, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(TimeCopTheme.textSecondary)
                    }

                    // Editable Time Display
                    if isEditingTime {
                        TextField(store.formattedTime, text: $timeInputText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 36, weight: .light))
                            .monospacedDigit()
                            .multilineTextAlignment(.center)
                            .foregroundStyle(TimeCopTheme.textPrimary)
                            .focused($isTimeFieldFocused)
                            .frame(width: 138, height: 50)
                            .glassEffect(.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .pointerStyle(.horizontalText)
                            .onSubmit {
                                commitEditedTime(startImmediately: true)
                            }
                            .onExitCommand {
                                cancelEditingTime()
                            }
                            .onChange(of: isTimeFieldFocused) { _, focused in
                                if !focused && isEditingTime {
                                    commitEditedTime(startImmediately: false)
                                }
                            }
                            .padding(.top, 1)
                    } else {
                        Button {
                            beginEditingTime()
                        } label: {
                            Text(store.formattedTime)
                                .font(.system(size: 44, weight: .thin))
                                .monospacedDigit()
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [TimeCopTheme.textPrimary, accent],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .contentTransition(.numericText())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 1)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(isHoveringTime ? Color.primary.opacity(0.08) : Color.clear)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .strokeBorder(
                                                    isHoveringTime ? Color.white.opacity(0.18) : Color.clear,
                                                    lineWidth: 0.6
                                                )
                                        )
                                )
                                .animation(.easeOut(duration: 0.14), value: isHoveringTime)
                        }
                        .buttonStyle(.plain)
                        .onHover { isHoveringTime = $0 }
                        .pointerStyle(.horizontalText)
                        .help("Click to type custom time (e.g. 12, 12:30, 45s)")
                        .padding(.top, 1)
                    }

                    Group {
                        if isEditingTime {
                            Text("e.g. 12, 12:30, 45s · ↵ start")
                                .foregroundStyle(accent.opacity(0.9))
                        } else if isHoveringTime {
                            Text("Click to edit time")
                                .foregroundStyle(TimeCopTheme.textSecondary)
                        } else if let endsAt = store.estimatedEndTimeString() {
                            Text(endsAt)
                                .foregroundStyle(TimeCopTheme.textSecondary)
                        } else if store.mode == .general && store.runState == .idle {
                            Text("Click time or drag droplet")
                                .foregroundStyle(TimeCopTheme.textMuted)
                        } else {
                            Text(" ")
                        }
                    }
                    .font(.system(size: 10.5, weight: .regular))

                    Button {
                        if isEditingTime {
                            commitEditedTime(startImmediately: true)
                        } else {
                            store.toggleStartPause()
                        }
                    } label: {
                        Image(systemName: store.runState == .running ? "pause.fill" : "play.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(TimeCopTheme.textPrimary)
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 56, height: 32)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.tint(accent.opacity(0.36)).interactive(), in: Capsule())
                    .interactiveCursor(.link, hoverScale: 1.06)
                    .help(store.runState == .running ? "Pause" : "Start")
                    .padding(.top, 3)
                }
                .padding(.top, 4)

                // Interactive Liquid Glass Droplet Knob
                ZStack {
                    Circle()
                        .fill(accent)
                        .frame(width: 6, height: 6)
                        .shadow(color: accent.opacity(0.5), radius: 3)
                }
                .frame(width: knobSize, height: knobSize)
                .glassEffect(.regular.tint(accent.opacity(0.35)).interactive(), in: Circle())
                .scaleEffect(isDraggingKnob ? 1.18 : (isHoveringKnob ? 1.12 : 1.0))
                .animation(.easeOut(duration: 0.14), value: isHoveringKnob)
                .frame(width: 34, height: 34)
                .contentShape(Circle())
                .position(knobPosition)
                .onHover { isHoveringKnob = $0 }
                .pointerStyle(isDraggingKnob ? .grabActive : .grabIdle)
                .gesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .named("dialSpace"))
                        .onChanged { value in
                            if isEditingTime { cancelEditingTime() }
                            isDraggingKnob = true
                            let dx = value.location.x - radius
                            let dy = value.location.y - radius
                            var angle = atan2(dy, dx) + (.pi / 2)
                            if angle < 0 { angle += 2 * .pi }
                            let fraction = min(1.0, max(0.02, angle / (2 * .pi)))
                            store.scrubProgress(fraction)
                        }
                        .onEnded { _ in
                            isDraggingKnob = false
                        }
                )
            }
            .frame(width: dialSize, height: dialSize)
            .coordinateSpace(name: "dialSpace")
        }
        .frame(width: dialSize + 64, height: dialSize + 24)
    }

    private func beginEditingTime() {
        if store.runState == .running {
            store.pause()
        }
        timeInputText = ""
        isHoveringTime = false
        isEditingTime = true
        DispatchQueue.main.async {
            isTimeFieldFocused = true
        }
    }

    private func commitEditedTime(startImmediately: Bool) {
        let raw = timeInputText
        isEditingTime = false
        isTimeFieldFocused = false
        timeInputText = ""

        if let seconds = TimerStore.parseDurationInput(raw) {
            store.setCustomDuration(seconds: seconds, startImmediately: startImmediately)
        } else if startImmediately {
            store.start()
        }
    }

    private func cancelEditingTime() {
        isEditingTime = false
        isTimeFieldFocused = false
        timeInputText = ""
    }
}
