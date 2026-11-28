import SwiftUI
import FastingCore

/// Edit a fast's times and goal, or add a fast you forgot to log.
struct FastEditor: View {
    let fast: Fast

    @Environment(FastingModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    // Plain defaults here; the real values are copied in from `fast` in `onAppear`.
    @State private var start = Date.now
    @State private var end = Date.now
    @State private var goalSeconds: TimeInterval = FastingData.defaultGoalSeconds
    @State private var showingCustomGoal = false
    /// Fixed when the editor opens, so the pickers' limits don't shift while you're using them.
    @State private var latest = Date.now
    @State private var loaded = false

    init(fast: Fast) {
        self.fast = fast
    }

    var body: some View {
        let isValid = fast.isActive ? start.isOnOrBefore(latest) : end.isAfter(start)
        let isNew = !model.data.fasts.contains { $0.id == fast.id }
        let length = fast.isActive ? latest.timeIntervalSince(start) : end.timeIntervalSince(start)
        let met = length >= goalSeconds

        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 4) {
                        Text(Format.hoursMinutes(length))
                            .font(Theme.numerals(40))
                            .contentTransition(.numericText())
                        Label(met ? "Goal met" : "Short of \(Format.goal(seconds: goalSeconds)) goal",
                              systemImage: met ? "checkmark.circle.fill" : "circle.dashed")
                            .font(.subheadline)
                            .foregroundStyle(met ? Theme.success : Color.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                    .accessibilityElement(children: .combine)
                }

                Section {
                    DatePicker("Started", selection: $start, in: ...latest)
                    if !fast.isActive {
                        DatePicker("Ended", selection: $end, in: Date.span(Date.earlier(start, latest), latest))
                    }
                }

                Section {
                    Menu {
                        ForEach(FastingPreset.all) { preset in
                            Button("\(preset.title) · \(preset.subtitle)") {
                                goalSeconds = preset.seconds
                                showingCustomGoal = false
                            }
                        }
                        Divider()
                        Button("Custom…") { showingCustomGoal = true }
                    } label: {
                        LabeledContent("Goal") {
                            HStack(spacing: 4) {
                                Text(Format.goal(seconds: goalSeconds))
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption)
                            }
                            .foregroundStyle(Theme.accent)
                        }
                    }
                    .foregroundStyle(.primary)

                    if showingCustomGoal {
                        DurationWheels(seconds: $goalSeconds)
                    }
                }

                if !isNew {
                    Section {
                        Button("Delete fast", role: .destructive) {
                            model.delete(fast)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "Add past fast" : "Edit fast")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) {
                        Image(systemName: "checkmark")
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(!isValid)
                    .accessibilityLabel("Save")
                }
            }
            .animation(.snappy, value: showingCustomGoal)
        }
        .tint(Theme.accent)
        .presentationDetents([.medium, .large])
        .onAppear {
            guard !loaded else { return }
            loaded = true
            latest = .now
            start = Date.earlier(fast.start, latest)
            end = fast.end ?? latest
            goalSeconds = CustomDuration.clamp(fast.goalSeconds)
            showingCustomGoal = FastingPreset.matching(seconds: goalSeconds) == nil
        }
    }

    private func save() {
        var updated = fast
        updated.start = start
        updated.end = fast.isActive ? nil : Date.later(end, start)
        updated.goalSeconds = goalSeconds
        model.save(updated)
        dismiss()
    }
}
