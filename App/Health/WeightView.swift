import SwiftUI
import Charts
import FastingCore

/// Weight from Apple Health, with your fasts shaded behind it.
struct WeightView: View {
    @Environment(FastingModel.self) private var model
    @Environment(AccessStore.self) private var access
    @State private var weights = WeightStore()
    @State private var logging = false
    @State private var showingPaywall = false

    var body: some View {
        List {
            if !access.canStartFasts {
                locked
            } else {
                switch weights.status {
                case .loading:
                    ProgressView().frame(maxWidth: .infinity)
                case .unavailable:
                    ContentUnavailableView("Apple Health isn't available", systemImage: "heart.slash",
                                           description: Text("This device doesn't have the Health app."))
                case .ready:
                    if weights.points.isEmpty {
                        empty
                    } else {
                        summary
                        chartSection
                        recent
                    }
                }
            }
        }
        .navigationTitle("Weight")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if access.canStartFasts, weights.status == .ready {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        logging = true
                    } label: {
                        Label("Log weight", systemImage: "plus")
                    }
                }
            }
        }
        .sheet(isPresented: $logging) {
            LogWeightSheet(weights: weights)
        }
        .sheet(isPresented: $showingPaywall) {
            PaywallView().environment(access)
        }
        .task {
            guard access.canStartFasts else { return }
            await weights.start()
        }
        .tint(Theme.accent)
    }

    private var locked: some View {
        ContentUnavailableView {
            Label("Weight is part of Stillfast", systemImage: "lock")
        } description: {
            Text("See your weight from Apple Health beside your fasts.")
        } actions: {
            Button("See options") { showingPaywall = true }
                .buttonStyle(.glassProminent)
        }
    }

    private var empty: some View {
        ContentUnavailableView {
            Label("No weights yet", systemImage: "scalemass")
        } description: {
            Text("Log your weight here or in the Health app. If you turned off access, allow it in Settings → Health → Data Access & Devices → Stillfast.")
        } actions: {
            Button("Log weight") { logging = true }
                .buttonStyle(.glassProminent)
        }
    }

    private var summary: some View {
        Section {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Latest").font(.subheadline).foregroundStyle(.secondary)
                    Text(format(weights.latest?.value ?? 0)).font(Theme.numerals(34))
                }
                Spacer()
                if let change = weights.thirtyDayChange {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("30 days").font(.subheadline).foregroundStyle(.secondary)
                        Text((change > 0 ? "+" : "") + format(change))
                            .font(Theme.numerals(20))
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var chartSection: some View {
        let values = weights.points.map(\.value)
        let low = (values.min() ?? 0) - 1
        let high = (values.max() ?? 0) + 1
        let firstDate = weights.points.first?.date ?? .now
        let fasts = model.completedFasts.filter { ($0.end ?? .now).isAfter(firstDate) }

        return Section {
            Chart {
                ForEach(fasts) { fast in
                    RectangleMark(xStart: .value("Fast start", fast.start),
                                  xEnd: .value("Fast end", fast.end ?? .now),
                                  yStart: .value("Low", low),
                                  yEnd: .value("High", high))
                        .foregroundStyle(Theme.accent.opacity(0.10))
                }
                ForEach(weights.points) { point in
                    LineMark(x: .value("Date", point.date), y: .value("Weight", point.value))
                        .foregroundStyle(Theme.accent)
                        .interpolationMethod(.monotone)
                    PointMark(x: .value("Date", point.date), y: .value("Weight", point.value))
                        .foregroundStyle(Theme.accent)
                        .symbolSize(24)
                }
            }
            .chartYScale(domain: low...high)
            .chartYAxisLabel(weights.unitLabel)
            .frame(height: 220)
            .padding(.vertical, 6)
            .accessibilityLabel("Weight chart, last 90 days, with fasts shaded")
        } footer: {
            Text("Shaded bands are your fasts.")
        }
    }

    private var recent: some View {
        Section("Recent") {
            ForEach(weights.points.suffix(10).reversed()) { point in
                LabeledContent(point.date.formatted(date: .abbreviated, time: .omitted), value: format(point.value))
            }
        }
    }

    private func format(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(1)))) \(weights.unitLabel)"
    }
}

/// Enter a weight and save it to Apple Health.
private struct LogWeightSheet: View {
    let weights: WeightStore
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var date = Date.now
    @State private var latest = Date.now
    @State private var errorMessage: String?
    @FocusState private var focused: Bool

    private var value: Double? {
        Double(text.replacingOccurrences(of: ",", with: "."))
    }

    var body: some View {
        NavigationStack {
            Form {
                HStack {
                    TextField("Weight", text: $text)
                        .keyboardType(.decimalPad)
                        .font(Theme.numerals(28))
                        .focused($focused)
                    Text(weights.unitLabel).foregroundStyle(.secondary)
                }
                DatePicker("Date", selection: $date, in: ...latest)
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle("Log weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await save() }
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .buttonStyle(.glassProminent)
                    .disabled((value ?? 0) <= 0)
                    .accessibilityLabel("Save")
                }
            }
            .onAppear {
                latest = .now
                if let last = weights.latest?.value {
                    text = last.formatted(.number.precision(.fractionLength(1)).grouping(.never))
                }
                focused = true
            }
        }
        .tint(Theme.accent)
        .presentationDetents([.medium])
    }

    private func save() async {
        guard let value, value > 0 else { return }
        do {
            try await weights.log(value, at: Date.earlier(date, latest))
            dismiss()
        } catch {
            errorMessage = "Couldn't save to Apple Health. Check that Stillfast is allowed to write weight in the Health app."
        }
    }
}
