import SwiftUI
import FastingCore

/// Settings → Fasting schedule: the days and time you plan to fast, with a reminder to start.
struct ScheduleView: View {
    @Environment(FastingModel.self) private var model
    @State private var schedule = FastingSchedule()
    @State private var showingCustomGoal = false
    @State private var loaded = false

    private var calendar: Calendar { .current }

    var body: some View {
        Form {
            Section {
                Toggle("Fasting schedule", isOn: $schedule.isEnabled)
            } footer: {
                Text("Plan the days and time you fast, and get a reminder to start.")
            }

            if schedule.isEnabled {
                Section {
                    summary
                }

                Section("Days") {
                    dayChips
                        .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
                }

                Section {
                    DatePicker("Start time", selection: startTime, displayedComponents: .hourAndMinute)

                    Menu {
                        ForEach(FastingPreset.all) { preset in
                            Button("\(preset.title) · \(preset.subtitle)") {
                                schedule.goalSeconds = preset.seconds
                                showingCustomGoal = false
                            }
                        }
                        Divider()
                        Button("Custom…") { showingCustomGoal = true }
                    } label: {
                        LabeledContent("Goal") {
                            HStack(spacing: 4) {
                                Text(Format.goal(seconds: schedule.goalSeconds))
                                Image(systemName: "chevron.up.chevron.down").font(.caption)
                            }
                            .foregroundStyle(Theme.accent)
                        }
                    }
                    .foregroundStyle(.primary)

                    if showingCustomGoal {
                        DurationWheels(seconds: $schedule.goalSeconds)
                    }
                }

                Section {
                    Toggle("Remind me to start", isOn: $schedule.remindAtStart)
                } footer: {
                    Text("The reminder has a Start fast button, so you can begin without opening the app.")
                }

                if schedule.weekdays.isEmpty {
                    Section {
                        Text("Choose at least one day.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Fasting schedule")
        .navigationBarTitleDisplayMode(.inline)
        .tint(Theme.accent)
        .animation(.snappy, value: schedule.isEnabled)
        .animation(.snappy, value: showingCustomGoal)
        .sensoryFeedback(.selection, trigger: schedule.weekdays)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            schedule = model.schedule
            showingCustomGoal = FastingPreset.matching(seconds: schedule.goalSeconds) == nil
        }
        .onChange(of: schedule) { old, new in
            guard loaded, new.isEnabled, !old.isEnabled else { return }
            Reminders.requestPermission()
        }
        // Save once the wheels stop moving, not on every tick (each save reschedules reminders,
        // writes to iCloud and updates the watch).
        .task(id: schedule) {
            guard loaded, schedule != model.schedule else { return }
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            model.saveSchedule(schedule)
        }
        .onDisappear {
            if loaded, schedule != model.schedule {
                model.saveSchedule(schedule)
            }
        }
    }

    /// One glance at the plan: days, start time, goal and the next fast.
    private var summary: some View {
        let start = calendar.date(bySettingHour: schedule.startHour, minute: schedule.startMinute, second: 0, of: .now) ?? .now
        let next = schedule.nextStart(after: .now, calendar: calendar)

        return HStack(spacing: Theme.Space.m) {
            SettingsIcon(symbol: "calendar")
                .scaleEffect(1.3)
                .padding(.horizontal, 4)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(schedule.daysSummary(calendar: calendar)) · \(start.formatted(date: .omitted, time: .shortened))")
                    .font(.headline)
                Text("\(Format.goal(seconds: schedule.goalSeconds)) fast")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let next {
                    Text("Next: \(nextLine(next))")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private var dayChips: some View {
        HStack(spacing: 6) {
            ForEach(FastingSchedule.orderedWeekdays(calendar: calendar), id: \.self) { weekday in
                let selected = schedule.weekdays.contains(weekday)
                Button {
                    if selected {
                        schedule.weekdays.remove(weekday)
                    } else {
                        schedule.weekdays.insert(weekday)
                    }
                } label: {
                    Text(calendar.veryShortWeekdaySymbols[weekday - 1])
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selected ? Theme.onAccent : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(selected ? Glass.regular.tint(Theme.accent).interactive() : Glass.regular.interactive(),
                             in: .circle)
                .accessibilityLabel(calendar.weekdaySymbols[weekday - 1])
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    /// The schedule's start time as a Date today, for the time picker.
    private var startTime: Binding<Date> {
        Binding {
            calendar.date(bySettingHour: schedule.startHour, minute: schedule.startMinute, second: 0, of: .now) ?? .now
        } set: { newValue in
            let parts = calendar.dateComponents([.hour, .minute], from: newValue)
            schedule.startHour = parts.hour ?? schedule.startHour
            schedule.startMinute = parts.minute ?? schedule.startMinute
        }
    }

    private func nextLine(_ start: Date) -> String {
        let end = start.addingTimeInterval(schedule.goalSeconds)
        let startText = start.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        let endText = end.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        return "\(startText) → \(endText)"
    }
}
