import SwiftUI
import FastingCore

/// All fasting stages, with the current one highlighted while a fast is running.
struct StagesView: View {
    @Environment(FastingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var showsDoneButton = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let elapsed = model.activeFast?.duration(at: context.date)
            let current = elapsed.map { FastingStage.stage(atElapsed: $0) }

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(FastingStage.all.enumerated()), id: \.element.id) { index, stage in
                        row(stage, state: state(of: stage, current: current),
                            isLast: index == FastingStage.all.count - 1, elapsed: elapsed)
                    }
                    Text(FastingStage.disclaimer)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.top, Theme.Space.l)
                }
                .padding(Theme.Space.m)
            }
            .background(Theme.background)
        }
        .navigationTitle("Fasting stages")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsDoneButton {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .tint(Theme.accent)
    }

    private enum StageState { case done, now, upcoming }

    private func state(of stage: FastingStage, current: FastingStage?) -> StageState {
        guard let current else { return .upcoming }
        if stage == current { return .now }
        return stage.startHour < current.startHour ? .done : .upcoming
    }

    /// One step of the timeline: a dot on a vertical line, then the stage's details.
    private func row(_ stage: FastingStage, state: StageState, isLast: Bool, elapsed: TimeInterval?) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.m) {
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(state == .upcoming ? Theme.track : Theme.accent)
                        .frame(width: 32, height: 32)
                    Image(systemName: state == .done ? "checkmark" : stage.symbol)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(state == .upcoming ? Color.secondary : Theme.onAccent)
                }
                if !isLast {
                    Rectangle()
                        .fill(state == .done ? Theme.accent : Theme.track)
                        .frame(width: 3)
                        .frame(maxHeight: .infinity)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(stage.name).font(.headline)
                    if state == .now {
                        Text("Now")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .foregroundStyle(Theme.onAccent)
                            .background(Theme.accent, in: Capsule())
                    }
                }
                Text(stage.startHour == 0 ? "From the start" : "From about \(Format.goal(stage.startHour))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(stage.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if state == .now, let elapsed, let next = FastingStage.next(afterElapsed: elapsed) {
                    Text("\(next.name) in \(Format.hoursMinutes(next.startSeconds - elapsed))")
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(.bottom, Theme.Space.l)
        }
        // Size each row to its text so the connecting line runs its full height.
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
