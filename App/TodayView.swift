import SwiftUI
import FastingCore

/// The main screen. One screen, no scrolling: the ring, one line of context, and the controls.
struct TodayView: View {
    @Environment(FastingModel.self) private var model
    @Environment(AccessStore.self) private var access
    @State private var showingPaywall = false
    @State private var showingGoal = false
    @State private var showingStages = false
    @State private var editingStart = false
    @State private var toast: ToastMessage?
    @State private var startCount = 0
    @State private var endCount = 0
    @State private var pickCount = 0
    @State private var celebration: Celebration?
    @State private var ringPulse = false
    @State private var stageBounce = 0
    @State private var stageHighlight = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// App Group key: the fast whose goal was last celebrated, so it is celebrated only once.
    private static let celebratedGoalKey = "celebratedGoalFastID"

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Spacer(minLength: Theme.Space.s)

                // Only this part refreshes every second.
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(spacing: Theme.Space.l) {
                        hero(now: context.date)
                        contextLine(now: context.date)
                    }
                }

                Spacer(minLength: Theme.Space.s)

                controls
            }
            .padding(.horizontal, 20)
            .padding(.bottom, Theme.Space.m)
            .background(Theme.background)
            .navigationTitle("Stillfast")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingStages = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    .accessibilityLabel("Fasting stages")
                }
            }
            .sheet(isPresented: $showingPaywall) {
                PaywallView().environment(access)
            }
            .sheet(isPresented: $showingGoal) {
                DurationPicker().environment(model)
            }
            .sheet(isPresented: $showingStages) {
                NavigationStack { StagesView(showsDoneButton: true) }
                    .environment(model)
                    .presentationDetents([.medium, .large])
            }
            .toast($toast, edge: .top)
            .celebration($celebration)
            .sensoryFeedback(.impact(weight: .medium), trigger: startCount)
            .sensoryFeedback(.success, trigger: endCount)
            .sensoryFeedback(.selection, trigger: pickCount)
        }
    }

    // MARK: Hero

    private func hero(now: Date) -> some View {
        let fast = model.activeFast
        let met = fast?.metGoal(at: now) ?? false

        return ZStack {
            ProgressRing(progress: fast?.progress(at: now) ?? 0, lineWidth: 18)

            VStack(spacing: 6) {
                if let fast {
                    Eyebrow(met ? "Goal reached" : "Fasting")
                    bigClock(fast.duration(at: now))
                    Text(met
                         ? "+\(Format.hoursMinutes(now.timeIntervalSince(fast.goalEnd))) past \(Format.goal(seconds: fast.goalSeconds))"
                         : "of \(Format.goal(seconds: fast.goalSeconds))")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(met ? Theme.accent : Color.secondary)
                } else if let last = model.completedFasts.first, let end = last.end {
                    Eyebrow("Since last fast")
                    bigClock(now.timeIntervalSince(end))
                    Text("Last fast \(Format.hoursMinutes(last.duration()))")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                } else {
                    Image(systemName: "leaf")
                        .font(.system(size: 44, weight: .light))
                        .foregroundStyle(Theme.accent)
                    Text("Ready when you are")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(40)
        }
        .frame(maxWidth: 330)
        // The ring completes with a short glow when the goal is reached.
        .scaleEffect(ringPulse && !reduceMotion ? 1.04 : 1)
        .shadow(color: Theme.accent.opacity(ringPulse ? 0.45 : 0), radius: ringPulse ? 28 : 0)
        .onChange(of: met) { old, new in
            if !old && new, let fast { celebrateGoal(fast) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(heroAccessibilityLabel(now: now))
    }

    private func bigClock(_ interval: TimeInterval) -> some View {
        Text(Format.clock(interval))
            .font(Theme.numerals(54))
            .contentTransition(.numericText())
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    private func heroAccessibilityLabel(now: Date) -> String {
        if let fast = model.activeFast {
            let elapsed = Duration.seconds(fast.duration(at: now)).formatted(.units(allowed: [.hours, .minutes], width: .wide))
            let goal = Duration.seconds(fast.goalSeconds).formatted(.units(allowed: [.hours, .minutes], width: .wide))
            return "Fasting for \(elapsed) of \(goal)"
        }
        return "Not fasting"
    }

    // MARK: Context line

    @ViewBuilder
    private func contextLine(now: Date) -> some View {
        if let fast = model.activeFast {
            let elapsed = fast.duration(at: now)
            let stage = FastingStage.stage(atElapsed: elapsed)
            let next = FastingStage.next(afterElapsed: elapsed)

            Button {
                showingStages = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: stage.symbol)
                        .foregroundStyle(Theme.accent)
                        .symbolEffect(.bounce, options: .nonRepeating, value: stageBounce)
                    Text(stage.name)
                        .fontWeight(.semibold)
                    if let next {
                        Text("· \(next.name) in \(Format.hoursMinutes(next.startSeconds - elapsed))")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .font(.subheadline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Theme.accent.opacity(stageHighlight ? 0.18 : 0), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows all fasting stages")
            // A gentle highlight when a new stage begins.
            .onChange(of: stage.id) { _, _ in stageChanged() }
            .sensoryFeedback(.selection, trigger: stageBounce)
        } else {
            VStack(spacing: 4) {
                if !access.canStartFasts {
                    Button {
                        showingPaywall = true
                    } label: {
                        Label(access.current == .notStarted ? "Start your free 7-day trial" : "Your free trial has ended · Unlock",
                              systemImage: "lock.open")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("Start now to finish at \(now.addingTimeInterval(model.goalSeconds), style: .time)")
                }
                if model.schedule.isEnabled, let next = model.schedule.nextStart(after: now) {
                    Label("Next scheduled fast \(next.formatted(.dateTime.weekday(.abbreviated).hour().minute()))",
                          systemImage: "calendar")
                        .font(.caption)
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: Controls

    private var controls: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(spacing: Theme.Space.m) {
                if let fast = model.activeFast {
                    HStack(spacing: 12) {
                        startedPill(fast)
                        goalPill(fast)
                    }
                } else {
                    presetChips
                }
                primaryButton
            }
        }
    }

    private var primaryButton: some View {
        Button {
            if model.activeFast == nil {
                guard access.canStartFasts else {
                    showingPaywall = true
                    return
                }
                model.start()
                startCount += 1
            } else {
                endFast()
            }
        } label: {
            Text(model.activeFast == nil ? "Start fast" : "End fast")
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
        .tint(Theme.accent)
    }

    private func endFast() {
        let history = model.data.fasts
        guard let finished = model.end() else { return }
        endCount += 1
        if let milestone = Milestone.earned(byEnding: finished, before: history) {
            celebration = Celebration(milestone)
        }
        let length = Format.hoursMinutes(finished.duration())
        let result = finished.metGoal() ? "goal met" : "goal \(Format.goal(seconds: finished.goalSeconds))"
        toast = ToastMessage(text: "Fast ended · \(length) · \(result)") {
            model.reopen(finished)
            celebration = nil
        }
    }

    /// The running fast just crossed its goal: glow the ring and celebrate, once per fast.
    private func celebrateGoal(_ fast: Fast) {
        let defaults = AppGroup.defaults
        guard defaults.string(forKey: Self.celebratedGoalKey) != fast.id.uuidString else { return }
        defaults.set(fast.id.uuidString, forKey: Self.celebratedGoalKey)
        celebration = Celebration(.goalReached(fast.goalSeconds))
        withAnimation(.easeOut(duration: 0.35)) { ringPulse = true }
        Task {
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(.easeInOut(duration: 0.8)) { ringPulse = false }
        }
    }

    private func stageChanged() {
        stageBounce += 1
        withAnimation(.easeOut(duration: 0.3)) { stageHighlight = true }
        Task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation(.easeInOut(duration: 0.8)) { stageHighlight = false }
        }
    }

    /// Shows the start time; tapping opens a small picker right there, no separate screen.
    private func startedPill(_ fast: Fast) -> some View {
        Button {
            editingStart = true
        } label: {
            pillLabel(title: "Started",
                      value: fast.start.formatted(date: .omitted, time: .shortened),
                      detail: dayName(fast.start))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
        .popover(isPresented: $editingStart) {
            StartTimePicker(start: fast.start) { model.updateStart($0) }
                .presentationCompactAdaptation(.popover)
        }
        .accessibilityHint("Changes when this fast started")
    }

    private func goalPill(_ fast: Fast) -> some View {
        Button {
            showingGoal = true
        } label: {
            pillLabel(title: "Goal \(Format.goal(seconds: fast.goalSeconds))",
                      value: fast.goalEnd.formatted(date: .omitted, time: .shortened),
                      detail: dayName(fast.goalEnd))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
        .accessibilityHint("Changes the fasting goal")
    }

    private func pillLabel(title: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold))
                .monospacedDigit()
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func dayName(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        if calendar.isDateInTomorrow(date) { return "Tomorrow" }
        return date.formatted(.dateTime.weekday(.wide))
    }

    /// Pick the goal before starting: one tap, right on the screen.
    private var presetChips: some View {
        let selected = FastingPreset.matching(seconds: model.goalSeconds)

        return ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(FastingPreset.all) { preset in
                        chip(title: preset.title, subtitle: preset.subtitle, isSelected: preset == selected) {
                            model.setGoal(seconds: preset.seconds)
                            pickCount += 1
                        }
                        .id(preset.hours)
                    }
                    chip(title: selected == nil ? Format.goal(seconds: model.goalSeconds) : "Custom",
                         subtitle: selected == nil ? "Custom" : "Any length",
                         isSelected: selected == nil) {
                        showingGoal = true
                    }
                    .id(0)
                }
                .padding(.vertical, 2)
            }
            .scrollClipDisabled()
            .onAppear {
                proxy.scrollTo(selected?.hours ?? 0, anchor: .center)
            }
        }
    }

    private func chip(title: String, subtitle: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(title)
                    .font(.headline.monospacedDigit())
                Text(subtitle)
                    .font(.caption2)
                    .opacity(0.8)
            }
            .foregroundStyle(isSelected ? Theme.onAccent : Color.primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(isSelected ? Glass.regular.tint(Theme.accent).interactive() : Glass.regular.interactive(),
                     in: .capsule)
        .accessibilityLabel("\(title), \(subtitle)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The small popover for changing when the current fast started.
/// The new time is saved once, when the popover closes, not on every turn of the wheel.
private struct StartTimePicker: View {
    let start: Date
    let onChange: (Date) -> Void

    @State private var value = Date.now
    @State private var latest = Date.now
    @State private var loaded = false

    var body: some View {
        DatePicker("Started", selection: $value, in: ...latest, displayedComponents: [.date, .hourAndMinute])
            .datePickerStyle(.wheel)
            .labelsHidden()
            .frame(width: 320)
            .padding(.horizontal, Theme.Space.s)
            .tint(Theme.accent)
            .onAppear {
                guard !loaded else { return }
                loaded = true
                latest = .now
                value = Date.earlier(start, latest)
            }
            .onDisappear {
                let picked = Date.earlier(value, latest)
                // Only save a real change (whole minutes; the wheel has no seconds).
                if abs(picked.timeIntervalSince(start)) >= 60 {
                    onChange(picked)
                }
            }
    }
}
