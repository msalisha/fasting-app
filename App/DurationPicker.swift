import SwiftUI
import FastingCore

/// Choose how long to fast. A preset applies with one tap; Custom allows any length
/// from 30 minutes to 7 days.
struct DurationPicker: View {
    @Environment(FastingModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var custom: TimeInterval = FastingData.defaultGoalSeconds
    @State private var showingCustom = false
    @State private var loaded = false

    private let columns = [GridItem(.adaptive(minimum: 92), spacing: 10)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    GlassEffectContainer(spacing: 10) {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(FastingPreset.all) { preset in
                                presetButton(preset)
                            }
                        }
                    }

                    customSection

                    Text(finishLine(for: showingCustom ? custom : model.goalSeconds))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(Theme.Space.m)
            }
            .navigationTitle("Fasting goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Close")
                }
            }
        }
        .tint(Theme.accent)
        .presentationDetents([.medium, .large])
        .sensoryFeedback(.selection, trigger: model.goalSeconds)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            custom = CustomDuration.clamp(model.goalSeconds)
            showingCustom = FastingPreset.matching(seconds: model.goalSeconds) == nil
        }
    }

    private func presetButton(_ preset: FastingPreset) -> some View {
        let selected = !showingCustom && FastingPreset.matching(seconds: model.goalSeconds) == preset

        return Button {
            model.setGoal(seconds: preset.seconds)
            dismiss()
        } label: {
            VStack(spacing: 2) {
                Text(preset.title).font(Theme.numerals(22))
                Text(preset.subtitle).font(.caption).opacity(0.8)
            }
            .foregroundStyle(selected ? Theme.onAccent : Color.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassEffect(selected ? Glass.regular.tint(Theme.accent).interactive() : Glass.regular.interactive(),
                     in: .rect(cornerRadius: 18))
        .accessibilityLabel("\(preset.hours) hours, \(preset.subtitle)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var customSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Button {
                withAnimation(.snappy) { showingCustom.toggle() }
            } label: {
                HStack {
                    Label("Custom", systemImage: "slider.horizontal.3")
                        .font(.headline)
                    Spacer()
                    Text(Format.goal(seconds: custom))
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(showingCustom ? Theme.accent : Color.secondary)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(showingCustom ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showingCustom {
                DurationWheels(seconds: $custom)

                Button {
                    model.setGoal(seconds: custom)
                    dismiss()
                } label: {
                    Text("Use \(Format.goal(seconds: custom))")
                        .font(.headline)
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .tint(Theme.accent)
            }
        }
        .card()
    }

    private func finishLine(for seconds: TimeInterval) -> String {
        if let fast = model.activeFast {
            let end = fast.start.addingTimeInterval(seconds)
            return "Your current fast would reach this goal at \(end.formatted(date: .omitted, time: .shortened)). Future fasts use it too."
        }
        let end = Date.now.addingTimeInterval(seconds)
        return "Start now and you'd reach it at \(end.formatted(date: .omitted, time: .shortened))."
    }
}

/// Hour and minute wheels bound to a length in seconds.
struct DurationWheels: View {
    @Binding var seconds: TimeInterval

    var body: some View {
        let parts = CustomDuration.split(seconds)

        HStack(spacing: 0) {
            Picker("Hours", selection: Binding(
                get: { parts.hours },
                set: { seconds = CustomDuration.combine(hours: $0, minutes: parts.minutes) })) {
                ForEach(0...CustomDuration.maxHours, id: \.self) { hour in
                    Text("\(hour) h").tag(hour)
                }
            }
            .pickerStyle(.wheel)

            Picker("Minutes", selection: Binding(
                get: { parts.minutes },
                set: { seconds = CustomDuration.combine(hours: parts.hours, minutes: $0) })) {
                ForEach(Array(stride(from: 0, to: 60, by: CustomDuration.stepMinutes)), id: \.self) { minute in
                    Text("\(minute) min").tag(minute)
                }
            }
            .pickerStyle(.wheel)
        }
        .frame(height: 130)
    }
}
