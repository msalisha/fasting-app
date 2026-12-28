import SwiftUI
import FastingCore

/// History: insight cards that celebrate progress, a month calendar of fasting hours,
/// and every fast grouped by week.
struct HistoryView: View {
    /// Switches to the Today tab (used by the empty state).
    var onStartFast: () -> Void = {}

    @Environment(FastingModel.self) private var model
    @State private var editing: Fast?
    @State private var toast: ToastMessage?
    @State private var month = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
    @State private var selectedDay: SelectedDay?

    var body: some View {
        NavigationStack {
            List {
                if model.data.fasts.isEmpty {
                    emptyState
                } else {
                    Section {
                        InsightCards(insights: FastingInsights(fasts: model.data.fasts))
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }

                    Section {
                        MonthCalendar(month: $month, fasts: model.data.fasts) { day in
                            selectedDay = SelectedDay(date: day)
                        }
                    }

                    ForEach(FastWeek.group(model.data.fasts)) { week in
                        Section(weekTitle(week.weekStart)) {
                            ForEach(week.fasts) { fast in
                                fastRow(fast)
                            }
                        }
                    }
                }
            }
            .listSectionSpacing(.compact)
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        let end = Date.now
                        editing = Fast(start: end.addingTimeInterval(-model.goalSeconds), end: end, goalSeconds: model.goalSeconds)
                    } label: {
                        Label("Add past fast", systemImage: "plus")
                    }
                }
            }
            .sheet(item: $editing) { FastEditor(fast: $0).environment(model) }
            .sheet(item: $selectedDay) { day in
                DayFastsSheet(day: day.date) { fast in
                    selectedDay = nil
                    editing = fast
                }
                .environment(model)
            }
            .toast($toast)
            .sensoryFeedback(.success, trigger: toast?.id) { _, new in new != nil }
        }
        .tint(Theme.accent)
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Your first fast will appear here", systemImage: "leaf")
        } description: {
            Text("Start a fast on the Today tab, or add one you forgot to log with +.")
        } actions: {
            Button("Start a fast", action: onStartFast)
                .buttonStyle(.glassProminent)
                .tint(Theme.accent)
        }
        .listRowBackground(Color.clear)
    }

    private func fastRow(_ fast: Fast) -> some View {
        Button { editing = fast } label: { FastRow(fast: fast) }
            .foregroundStyle(.primary)
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    delete(fast)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                Button {
                    editing = fast
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                .tint(Theme.accent)
            }
            .contextMenu {
                Button {
                    editing = fast
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    delete(fast)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
    }

    private func weekTitle(_ weekStart: Date) -> String {
        let calendar = Calendar.current
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now)?.start
        if weekStart == thisWeek { return "This week" }
        if let thisWeek, let last = calendar.date(byAdding: .weekOfYear, value: -1, to: thisWeek), weekStart == last {
            return "Last week"
        }
        let end = calendar.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
        return (weekStart..<end).formatted(.interval.month(.abbreviated).day())
    }

    /// Deletes straight away and offers Undo, instead of asking "Are you sure?".
    private func delete(_ fast: Fast) {
        model.delete(fast)
        toast = ToastMessage(text: "Fast deleted") {
            model.save(fast)
        }
    }
}

private struct SelectedDay: Identifiable {
    let date: Date
    var id: Date { date }
}

// MARK: - Insight cards

/// Swipeable cards: streak (in the accent colour), average, consistency and longest fast.
private struct InsightCards: View {
    let insights: FastingInsights

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                streakCard
                    .containerRelativeFrame(.horizontal, count: 10, span: 7, spacing: 10)
                averageCard
                    .containerRelativeFrame(.horizontal, count: 2, spacing: 10)
                consistencyCard
                    .containerRelativeFrame(.horizontal, count: 2, spacing: 10)
                longestCard
                    .containerRelativeFrame(.horizontal, count: 2, spacing: 10)
                NavigationLink {
                    WeightView()
                } label: {
                    weightCard
                }
                .buttonStyle(.plain)
                .containerRelativeFrame(.horizontal, count: 2, spacing: 10)
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .contentMargins(.horizontal, 20, for: .scrollContent)
        .padding(.vertical, 4)
    }

    private var streakCard: some View {
        let days = insights.streak
        let since = insights.streakStart.map { $0.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) }

        return card(background: Theme.accent, foreground: Theme.onAccent) {
            Text("Current streak").font(.subheadline.weight(.medium)).opacity(0.85)
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(days)").font(Theme.numerals(48, weight: .bold))
                Text(days == 1 ? "fast" : "fasts").font(.headline)
            }
            Text(days == 0 ? "Meet your next goal to start one" : "Goal met every fast since \(since ?? "")")
                .font(.footnote)
                .opacity(0.85)
                .lineLimit(2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(days == 0 ? "No current streak" : "Streak of \(days) fasts that met their goal, since \(since ?? "")")
    }

    private var averageCard: some View {
        card {
            Text("Average").font(.subheadline).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(Format.hoursMinutes(insights.average)).font(Theme.numerals(22))
                .lineLimit(1).minimumScaleFactor(0.7)
            Text("last 4 weeks").font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var consistencyCard: some View {
        let percent = Int((insights.consistency * 100).rounded())

        return card {
            Text("Goals met").font(.subheadline).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            ZStack {
                ProgressRing(progress: insights.consistency, lineWidth: 7)
                Text("\(percent)%").font(Theme.numerals(15, weight: .bold))
            }
            .frame(width: 64, height: 64)
            Text("last 4 weeks").font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(percent) percent of fasts in the last 4 weeks met their goal")
    }

    private var longestCard: some View {
        card {
            Text("Longest").font(.subheadline).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(Format.hoursMinutes(insights.longest?.duration() ?? 0)).font(Theme.numerals(22))
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(insights.longest?.start.formatted(.dateTime.day().month(.abbreviated)) ?? "–")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    /// Opens the weight screen; the Health permission is only asked there.
    private var weightCard: some View {
        card {
            Label("Weight", systemImage: "heart.fill")
                .font(.subheadline)
                .foregroundStyle(.pink)
            Spacer(minLength: 8)
            Text("From Apple Health, beside your fasts")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows your weight from Apple Health")
    }

    private func card<Content: View>(background: Color = Theme.card, foreground: Color = .primary,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4, content: content)
            .foregroundStyle(foreground)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            .background(background, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
    }
}

// MARK: - Month calendar

/// A month of days, each shaded by how long you fasted that day. Tap a day to see its fasts.
private struct MonthCalendar: View {
    @Binding var month: Date
    let fasts: [Fast]
    let onSelect: (Date) -> Void

    private var calendar: Calendar { .current }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
    /// Hours at which a day is shaded fully.
    private let fullHours = 20.0

    var body: some View {
        let grid = MonthGrid.make(for: month, calendar: calendar)
        let hours = DailyHours.hours(inMonthOf: month, fasts: fasts, calendar: calendar)
        let isCurrentMonth = calendar.isDate(month, equalTo: .now, toGranularity: .month)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(month.formatted(.dateTime.month(.wide).year()))
                    .font(.headline)
                Spacer()
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                    .accessibilityLabel("Previous month")
                Button { shift(1) } label: { Image(systemName: "chevron.right") }
                    .disabled(isCurrentMonth)
                    .accessibilityLabel("Next month")
            }
            .buttonStyle(.borderless)
            .font(.headline)

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(FastingSchedule.orderedWeekdays(calendar: calendar), id: \.self) { weekday in
                    Text(calendar.veryShortWeekdaySymbols[weekday - 1])
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                if let grid {
                    ForEach(0..<grid.leadingBlanks, id: \.self) { _ in
                        Color.clear.frame(height: 1)
                    }
                    ForEach(grid.days, id: \.self) { day in
                        dayCell(day, hours: hours[day] ?? 0)
                    }
                }
            }

            HStack(spacing: 6) {
                Text("Darker = longer fast")
                Spacer()
                ForEach([0.0, 0.33, 0.66, 1.0], id: \.self) { level in
                    RoundedRectangle(cornerRadius: 3).fill(shade(level)).frame(width: 12, height: 12)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        }
        .padding(.vertical, 6)
        .sensoryFeedback(.selection, trigger: month)
    }

    private func dayCell(_ day: Date, hours: Double) -> some View {
        let level = min(1, hours / fullHours)
        let isToday = calendar.isDateInToday(day)
        let isFuture = day.isAfter(.now)

        return Button {
            onSelect(day)
        } label: {
            Text("\(calendar.component(.day, from: day))")
                .font(.footnote.weight(isToday ? .bold : .regular).monospacedDigit())
                .foregroundStyle(level > 0.6 ? Theme.onAccent : (isFuture ? Color.secondary : Color.primary))
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(shade(level), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay {
                    if isToday {
                        RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.accent, lineWidth: 2)
                    }
                }
        }
        .buttonStyle(.plain)
        .disabled(hours == 0)
        .accessibilityLabel("\(day.formatted(.dateTime.weekday(.wide).day().month(.wide))), \(hours == 0 ? "no fasting" : Format.hoursMinutes(hours * 3600) + " fasting")")
    }

    private func shade(_ level: Double) -> Color {
        level == 0 ? Theme.track : Theme.accent.opacity(0.25 + 0.75 * level)
    }

    private func shift(_ months: Int) {
        guard let next = calendar.date(byAdding: .month, value: months, to: month),
              !next.isAfter(.now) || calendar.isDate(next, equalTo: .now, toGranularity: .month)
        else { return }
        withAnimation(.snappy) { month = next }
    }
}

// MARK: - Day sheet

/// The fasts that touched one calendar day.
private struct DayFastsSheet: View {
    let day: Date
    let onEdit: (Fast) -> Void

    @Environment(FastingModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let calendar = Calendar.current
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: day) ?? day
        let fasts = model.data.fasts.filter { fast in
            fast.start.isBefore(dayEnd) && (fast.end ?? .now).isAfter(day)
        }

        NavigationStack {
            List(fasts) { fast in
                Button { onEdit(fast) } label: { FastRow(fast: fast) }
                    .foregroundStyle(.primary)
            }
            .navigationTitle(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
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
        .presentationDetents([.medium])
        .tint(Theme.accent)
    }
}

// MARK: - Row

private struct FastRow: View {
    let fast: Fast

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(fast.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                    .font(.headline)
                Text(timeRange)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if fast.isActive {
                Text("In progress").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
            } else {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Format.hoursMinutes(fast.duration())).font(.body.monospacedDigit().weight(.semibold))
                    Label(fast.metGoal() ? "Goal met" : "Goal \(Format.goal(seconds: fast.goalSeconds))",
                          systemImage: fast.metGoal() ? "checkmark.circle.fill" : "circle")
                        .font(.caption2)
                        .foregroundStyle(fast.metGoal() ? Theme.success : Color.secondary)
                }
            }
        }
    }

    private var timeRange: String {
        let start = fast.start.formatted(date: .omitted, time: .shortened)
        guard let end = fast.end else { return "\(start) – now" }
        return "\(start) – \(end.formatted(date: .omitted, time: .shortened))"
    }
}
