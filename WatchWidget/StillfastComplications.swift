import WidgetKit
import SwiftUI
import FastingCore

@main
struct StillfastWatchWidgets: WidgetBundle {
    var body: some Widget {
        StillfastComplication()
    }
}

struct ComplicationEntry: TimelineEntry {
    let date: Date
    let state: WatchState
}

struct ComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> ComplicationEntry {
        var state = WatchState.empty
        state.activeStart = .now.addingTimeInterval(-10 * 3600)
        return ComplicationEntry(date: .now, state: state)
    }

    func getSnapshot(in context: Context, completion: @escaping (ComplicationEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : ComplicationEntry(date: .now, state: WatchStateStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ComplicationEntry>) -> Void) {
        let state = WatchStateStore.load()
        let now = Date.now
        guard state.isFasting else {
            completion(Timeline(entries: [ComplicationEntry(date: now, state: state)], policy: .after(now.addingTimeInterval(3600))))
            return
        }
        // Timers tick by themselves; these entries move the gauges along.
        let entries = (0..<48).map { ComplicationEntry(date: now.addingTimeInterval(Double($0) * 300), state: state) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct StillfastComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StillfastComplication", provider: ComplicationProvider()) { entry in
            ComplicationView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Stillfast")
        .description("Your current fast.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

private struct ComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ComplicationEntry

    private var state: WatchState { entry.state }
    private var accent: Color { WatchTheme.accent(state.accentTheme) }
    private var progress: Double { state.progress(at: entry.date) }

    var body: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryCorner: corner
        default: inline
        }
    }

    private var timer: Text {
        Text(timerInterval: Date.span(state.activeStart ?? entry.date, .distantFuture), countsDown: false, showsHours: true)
    }

    @ViewBuilder
    private var circular: some View {
        if state.isFasting {
            Gauge(value: progress) {
                Image(systemName: "leaf")
            } currentValueLabel: {
                Text("\(Int(state.elapsed(at: entry.date) / 3600))h")
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(accent)
            .widgetAccentable()
        } else {
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "leaf").font(.title3)
            }
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            if state.isFasting {
                HStack {
                    Text(progress >= 1 ? "Goal reached" : "Fasting")
                    Spacer(minLength: 4)
                    Text(Format.goal(seconds: state.activeGoalSeconds)).foregroundStyle(.secondary)
                }
                .font(.caption.weight(.semibold))
                .widgetAccentable()
                timer
                    .font(.system(.title3, design: .rounded).weight(.semibold).monospacedDigit())
                    .lineLimit(1)
                Gauge(value: progress) { EmptyView() }
                    .gaugeStyle(.accessoryLinearCapacity)
                    .tint(accent)
                    .widgetAccentable()
            } else {
                Text("Not fasting")
                    .font(.caption.weight(.semibold))
                    .widgetAccentable()
                if let last = state.lastFastSeconds {
                    Text("Last \(Format.hoursMinutes(last))")
                        .font(.system(.body, design: .rounded).monospacedDigit())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var corner: some View {
        if state.isFasting {
            Image(systemName: "leaf")
                .font(.title3)
                .widgetLabel {
                    ProgressView(value: progress)
                        .tint(accent)
                        .widgetAccentable()
                }
        } else {
            Image(systemName: "leaf")
                .font(.title3)
                .widgetLabel("Stillfast")
        }
    }

    @ViewBuilder
    private var inline: some View {
        if state.isFasting {
            Label {
                timer
            } icon: {
                Image(systemName: "leaf")
            }
        } else {
            Label("Not fasting", systemImage: "leaf")
        }
    }
}
