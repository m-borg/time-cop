import AppKit
import SwiftUI

struct SettingsView: View {
    @Bindable var store: TimerStore

    private var accent: Color {
        TimeCopTheme.accentColor(for: store)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Floating Liquid Glass Header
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

                    Text("Settings")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(TimeCopTheme.textPrimary)

                    Spacer()

                    Color.clear.frame(width: 60, height: 28)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    sectionHeader("INTERVALS")
                    VStack(spacing: 0) {
                        stepperRow("Focus duration", value: $store.settings.focusMinutes, range: 1...120, unit: "min")
                        Divider().overlay(TimeCopTheme.divider)
                        stepperRow("Short break", value: $store.settings.shortBreakMinutes, range: 1...60, unit: "min")
                        Divider().overlay(TimeCopTheme.divider)
                        stepperRow("Long break", value: $store.settings.longBreakMinutes, range: 1...60, unit: "min")
                        Divider().overlay(TimeCopTheme.divider)
                        stepperRow("Long break after", value: $store.settings.intervalsBeforeLongBreak, range: 2...10, unit: "int")
                        Divider().overlay(TimeCopTheme.divider)
                        stepperRow("Daily goal", value: $store.settings.dailyGoalIntervals, range: 1...30, unit: "/day")
                    }
                    .glassCardSurface(cornerRadius: 12)

                    sectionHeader("MENU BAR & EFFICIENCY")
                    VStack(spacing: 0) {
                        HStack {
                            Text("Menu bar display")
                                .font(.system(size: 12.5))
                                .foregroundStyle(TimeCopTheme.textPrimary)
                            Spacer()
                            Picker("", selection: $store.settings.menuBarTimeFormat) {
                                ForEach(MenuBarTimeFormat.allCases, id: \.self) { format in
                                    Text(format.label).tag(format)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 158)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)

                        Divider().overlay(TimeCopTheme.divider)
                        toggleRow("Auto-start breaks", isOn: $store.settings.autoStartBreaks)
                        Divider().overlay(TimeCopTheme.divider)
                        toggleRow("Auto-start focus", isOn: $store.settings.autoStartFocus)
                    }
                    .glassCardSurface(cornerRadius: 12)

                    sectionHeader("SOUND & FOCUS AIDS")
                    VStack(spacing: 0) {
                        HStack(spacing: 6) {
                            Text("Alarm sound")
                                .font(.system(size: 12.5))
                                .foregroundStyle(TimeCopTheme.textPrimary)
                            Spacer()
                            Picker("", selection: $store.settings.soundName) {
                                ForEach(AppSettings.availableSounds, id: \.self) { sound in
                                    Text(sound).tag(sound)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 112)
                            .onChange(of: store.settings.soundName) { _, newSound in
                                store.previewSound(newSound)
                            }

                            Button("Test") {
                                store.testAlarm()
                            }
                            .font(.system(size: 10.5, weight: .semibold))
                            .buttonStyle(.glass)
                            .controlSize(.mini)
                            .pointerStyle(store.settings.soundName == "None" ? .default : .link)
                            .disabled(store.settings.soundName == "None")
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)

                        if store.isSystemAudioMuted {
                            HStack(spacing: 5) {
                                Image(systemName: "speaker.slash.fill")
                                    .font(.system(size: 10))
                                Text("Mac output is muted — unmute to hear alarms")
                                    .font(.system(size: 10.5, weight: .medium))
                                Spacer()
                            }
                            .foregroundStyle(TimeCopTheme.generalAmber)
                            .padding(.horizontal, 12)
                            .padding(.bottom, 7)
                        }

                        Divider().overlay(TimeCopTheme.divider)
                        toggleRow("Repeat alarm until dismissed", isOn: $store.settings.repeatAlarmUntilDismissed)
                        Divider().overlay(TimeCopTheme.divider)
                        toggleRow("Show floating completion banner", isOn: $store.settings.showCompletionBanner)
                        Divider().overlay(TimeCopTheme.divider)
                        toggleRow("Gentle ticking sound", isOn: $store.settings.tickingEnabled)
                    }
                    .glassCardSurface(cornerRadius: 12)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }

            // Floating Liquid Glass Footer Actions
            GlassEffectContainer(spacing: 10) {
                HStack {
                    Button("Reset Today") {
                        store.resetTodaySessions()
                    }
                    .font(.system(size: 11.5, weight: .medium))
                    .buttonStyle(.glass)
                    .controlSize(.small)
                    .pointerStyle(.link)

                    Spacer()

                    Button("Quit Time Cop") {
                        NSApplication.shared.terminate(nil)
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .buttonStyle(.glassProminent)
                    .tint(accent)
                    .controlSize(.small)
                    .pointerStyle(.link)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .semibold))
            .tracking(0.8)
            .foregroundStyle(TimeCopTheme.textMuted)
            .padding(.horizontal, 4)
    }

    private func stepperRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>, unit: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12.5))
                .foregroundStyle(TimeCopTheme.textPrimary)

            Spacer()

            HStack(spacing: 6) {
                Button {
                    if value.wrappedValue > range.lowerBound {
                        value.wrappedValue -= 1
                    }
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 21, height: 21)
                        .background(Circle().fill(Color.primary.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .interactiveCursor(.link, hoverScale: 1.08, enabled: value.wrappedValue > range.lowerBound)

                Text("\(value.wrappedValue) \(unit)")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(accent)
                    .frame(minWidth: 48)

                Button {
                    if value.wrappedValue < range.upperBound {
                        value.wrappedValue += 1
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 21, height: 21)
                        .background(Circle().fill(Color.primary.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .interactiveCursor(.link, hoverScale: 1.08, enabled: value.wrappedValue < range.upperBound)
            }
            .foregroundStyle(TimeCopTheme.textSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .font(.system(size: 12.5))
                .foregroundStyle(TimeCopTheme.textPrimary)
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
