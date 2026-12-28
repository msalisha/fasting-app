import SwiftUI
import WatchKit
import FastingCore

/// The watch's only screen: ring with the timer, current stage, and one Start / End button.
struct WatchHomeView: View {
    @Environment(WatchModel.self) private var model
    @State private var choosingGoal = false
    @State private var goalPulse = false

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(spacing: 6) {
                    ring(now: context.date)
                    if model.state.isLocked == true && !model.state.isFasting {
                        Text("Unlock Stillfast on your iPhone to start fasts.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    } else {
                        actionButton
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, 10)
            }
            // Use the empty strip at the bottom, so the ring has room for its text.
            .ignoresSafeArea(edges: .bottom)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        choosingGoal = true
                    } label: {
                        Text(Format.goal(seconds: model.state.isFasting ? model.state.activeGoalSeconds : model.state.defaultGoalSeconds))
                            .font(.caption.weight(.semibold))
                            // The button is filled with the accent, so accent-coloured text would vanish.
                            .foregroundStyle(Color.black)
                    }
                    .accessibilityLabel("Goal")
                }
            }
            .sheet(isPresented: $choosingGoal) {
                WatchGoalPicker()
                    .environment(model)
            }
        }
        .tint(model.accent)
    }

    private func ring(now: Date) -> some View {
        let state = model.state

        return ZStack {
            Circle()
                .stroke(.white.opacity(0.15), lineWidth: 9)
            Circle()
                .trim(from: 0, to: max(0.001, state.progress(at: now)))
                .stroke(model.accent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut, value: state.progress(at: now))

            VStack(spacing: 1) {
                if state.isFasting {
                    let elapsed = state.elapsed(at: now)
                    Text(FastingStage.stage(atElapsed: elapsed).name)
                        .font(.caption2)
                        .foregroundStyle(model.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 6)
                    Text(Format.clock(elapsed))
                        .font(.system(.title2, design: .rounded).weight(.semibold).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text("of \(Format.goal(seconds: state.activeGoalSeconds))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Image(systemName: "leaf")
                        .foregroundStyle(model.accent)
                    if let end = state.lastFastEnd {
                        Text(Format.clock(now.timeIntervalSince(end)))
                            .font(.system(.body, design: .rounded).weight(.semibold).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text("since last fast")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Ready")
                            .font(.headline)
                    }
                }
            }
            .padding(11)
        }
        // Keep the text as narrow as the ring, so it shrinks to fit instead of running over it.
        .aspectRatio(1, contentMode: .fit)
        .padding(.horizontal, 6)
        // The ring glows and the wrist taps when the goal is reached.
        .scaleEffect(goalPulse ? 1.05 : 1)
        .shadow(color: model.accent.opacity(goalPulse ? 0.6 : 0), radius: goalPulse ? 16 : 0)
        .onChange(of: state.isFasting && state.progress(at: now) >= 1) { old, new in
            guard !old, new else { return }
            WKInterfaceDevice.current().play(.success)
            withAnimation(.easeOut(duration: 0.35)) { goalPulse = true }
            Task {
                try? await Task.sleep(for: .seconds(0.9))
                withAnimation(.easeInOut(duration: 0.8)) { goalPulse = false }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var actionButton: some View {
        Button {
            if model.state.isFasting {
                model.end()
            } else {
                model.start()
            }
        } label: {
            Text(model.state.isFasting ? "End fast" : "Start fast")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        // Start is the main action, filled with the accent; End is quieter, so it isn't tapped by accident.
        .buttonStyle(.borderedProminent)
        .controlSize(.small)
        .tint(model.state.isFasting ? Color.white.opacity(0.14) : model.accent)
        .foregroundStyle(model.state.isFasting ? model.accent : Color.black)
        .accessibilityHint(model.state.isFasting ? "Ends your current fast" : "Starts a fast with your goal")
    }
}

/// Presets in a list, plus a custom length set with the Digital Crown.
struct WatchGoalPicker: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(FastingPreset.all) { preset in
                    Button {
                        model.setGoal(preset.seconds)
                        dismiss()
                    } label: {
                        HStack {
                            Text(preset.title).font(.headline)
                            Spacer()
                            Text(preset.subtitle).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                NavigationLink("Custom") {
                    WatchCustomGoal { seconds in
                        model.setGoal(seconds)
                        dismiss()
                    }
                }
            }
            .navigationTitle("Goal")
        }
    }
}

/// Turn the Digital Crown to choose any length from 30 minutes to 7 days, in 5-minute steps.
private struct WatchCustomGoal: View {
    let onSet: (TimeInterval) -> Void
    @Environment(WatchModel.self) private var model
    @State private var hours: Double = 16
    @State private var loaded = false

    var body: some View {
        VStack(spacing: 8) {
            Text(Format.goal(seconds: CustomDuration.clamp(hours * 3600)))
                .font(.system(.title2, design: .rounded).weight(.semibold).monospacedDigit())
                .focusable()
                .digitalCrownRotation($hours, from: 0.5, through: Double(CustomDuration.maxHours),
                                      by: Double(CustomDuration.stepMinutes) / 60,
                                      sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)
            Text("Turn the Digital Crown")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Button("Set goal") {
                onSet(CustomDuration.clamp(hours * 3600))
            }
            .buttonStyle(.borderedProminent)
            .tint(model.accent)
            .foregroundStyle(.black)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            hours = model.state.defaultGoalSeconds / 3600
        }
    }
}
