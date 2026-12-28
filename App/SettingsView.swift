import SwiftUI
import WidgetKit
import FastingCore

struct SettingsView: View {
    @Environment(FastingModel.self) private var model
    @Environment(AccessStore.self) private var access
    @State private var showingPaywall = false
    @AppStorage(Reminders.goalReachedKey, store: AppGroup.defaults) private var notifyGoalReached = true
    @AppStorage(Reminders.hourBeforeKey, store: AppGroup.defaults) private var notifyHourBefore = false
    @AppStorage(AccentTheme.storageKey, store: AppGroup.defaults) private var accentTheme = AccentTheme.sage.rawValue
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system.rawValue
    @AppStorage(LiveActivityController.enabledKey, store: AppGroup.defaults) private var liveActivity = true
    @State private var choosingGoal = false

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent {
                        Text(accessStatus)
                    } label: {
                        Label { Text("Stillfast") } icon: { SettingsIcon(symbol: "leaf.fill") }
                    }
                    if access.current != .full {
                        Button(access.current == .notStarted ? "Start free trial" : "Unlock for \(access.fullPrice)") {
                            showingPaywall = true
                        }
                    }
                    Button("Restore Purchases") { Task { await access.restore() } }
                        .disabled(access.isWorking)
                } header: {
                    Text("Access")
                } footer: {
                    Text("Free for 7 days, then a one-time purchase. No subscription.")
                }

                Section("Fasting") {
                    Button {
                        choosingGoal = true
                    } label: {
                        LabeledContent {
                            Text(Format.goal(seconds: model.goalSeconds))
                        } label: {
                            Label { Text("Default goal") } icon: { SettingsIcon(symbol: "target") }
                        }
                    }
                    .foregroundStyle(.primary)

                    NavigationLink {
                        ScheduleView()
                    } label: {
                        LabeledContent {
                            Text(model.schedule.isEnabled ? model.schedule.daysSummary() : "Off")
                        } label: {
                            Label { Text("Schedule") } icon: { SettingsIcon(symbol: "calendar", color: .indigo) }
                        }
                    }

                    NavigationLink {
                        StagesView()
                    } label: {
                        Label { Text("Fasting stages") } icon: { SettingsIcon(symbol: "leaf", color: .green) }
                    }
                }

                Section {
                    Toggle(isOn: $notifyGoalReached) {
                        Label { Text("Goal reached") } icon: { SettingsIcon(symbol: "bell.badge.fill", color: .red) }
                    }
                    Toggle(isOn: $notifyHourBefore) {
                        Label { Text("1 hour to go") } icon: { SettingsIcon(symbol: "hourglass", color: .orange) }
                    }
                } header: {
                    Text("Reminders")
                } footer: {
                    Text("Scheduled start reminders are set in Schedule.")
                }

                Section("Appearance") {
                    VStack(alignment: .leading, spacing: 12) {
                        Label { Text("Colour") } icon: { SettingsIcon(symbol: "paintpalette.fill") }
                        HStack(spacing: 10) {
                            ForEach(AccentTheme.allCases) { theme in
                                swatch(theme)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    Picker(selection: $appearance) {
                        ForEach(AppAppearance.allCases) { mode in
                            Text(mode.name).tag(mode.rawValue)
                        }
                    } label: {
                        Label { Text("Mode") } icon: { SettingsIcon(symbol: "circle.lefthalf.filled", color: .gray) }
                    }
                }

                Section {
                    Toggle(isOn: $liveActivity) {
                        Label { Text("Live Activity") } icon: { SettingsIcon(symbol: "lock.iphone", color: .blue) }
                    }
                } header: {
                    Text("Lock Screen")
                } footer: {
                    Text("A live timer on the Lock Screen and in the Dynamic Island while you fast. iOS stops Live Activities after about 8 hours; the Stillfast widget keeps going.")
                }

                Section {
                    DisclosureGroup {
                        Text(FastingStage.disclaimer)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } label: {
                        Label { Text("Health note") } icon: { SettingsIcon(symbol: "heart.text.square.fill", color: .pink) }
                    }
                    Link(destination: Links.support) {
                        Label { Text("Help & support") } icon: { SettingsIcon(symbol: "questionmark", color: .teal) }
                    }
                    Link(destination: Links.privacy) {
                        Label { Text("Privacy Policy") } icon: { SettingsIcon(symbol: "hand.raised.fill", color: .blue) }
                    }
                    LabeledContent {
                        Text(version)
                    } label: {
                        Label { Text("Version") } icon: { SettingsIcon(symbol: "info", color: .gray) }
                    }
                } header: {
                    Text("About")
                } footer: {
                    Text("Your fasts are stored on this iPhone and in your own iCloud. Stillfast has no accounts and collects no data.")
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $choosingGoal) {
                DurationPicker().environment(model)
            }
            .sheet(isPresented: $showingPaywall) {
                PaywallView().environment(access)
            }
            .onChange(of: liveActivity) { _, _ in
                LiveActivityController.sync(with: model.data)
            }
            .onChange(of: notifyGoalReached) { _, enabled in
                if enabled { Reminders.requestPermission() }
                Reminders.sync(with: model.data)
            }
            .onChange(of: notifyHourBefore) { _, enabled in
                if enabled { Reminders.requestPermission() }
                Reminders.sync(with: model.data)
            }
        }
        .tint(Theme.accent)
    }

    private var accessStatus: String {
        switch access.current {
        case .notStarted: "Trial not started"
        case .trial: "Free trial · \(access.current.trialDaysLeft(at: .now) ?? 1) days left"
        case .expired: "Trial ended"
        case .full: "Full access"
        }
    }

    private func swatch(_ theme: AccentTheme) -> some View {
        let selected = theme.rawValue == accentTheme

        return Button {
            accentTheme = theme.rawValue
            WidgetCenter.shared.reloadAllTimelines()
            PhoneSession.shared.push(model.data)
        } label: {
            Circle()
                .fill(theme.color)
                .frame(width: 36, height: 36)
                .overlay {
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.onAccent)
                    }
                }
                .padding(4)
                .overlay {
                    Circle().strokeBorder(selected ? theme.color : Color.clear, lineWidth: 2)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
