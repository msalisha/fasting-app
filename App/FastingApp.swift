import SwiftUI
import UserNotifications

@main
struct FastingApp: App {
    @State private var model = FastingModel()
    @State private var access = AccessStore()

    init() {
        UNUserNotificationCenter.current().delegate = NotificationHandler.shared
        Reminders.registerCategories()
        FastStore.onChange = { data in
            DispatchQueue.main.async { PhoneSession.shared.push(data) }
        }
        PhoneSession.shared.activate()
    }
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
                .environment(access)
                // The widget/control may have changed the data while we were in the background,
                // and the trial may have run out or a purchase arrived.
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    model.reload()
                    Task { await access.refresh() }
                }
                .onAppear {
                    NotificationHandler.shared.onChange = { model.reload() }
                    PhoneSession.shared.onChange = { model.reload() }
                    Reminders.sync(with: model.data)
                }
        }
    }
}

struct ContentView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage(AccentTheme.storageKey, store: AppGroup.defaults) private var accentTheme = AccentTheme.sage.rawValue
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system.rawValue
    @State private var tab = AppTab.today
    @State private var showingPaywall = false
    @Environment(FastingModel.self) private var model
    @Environment(AccessStore.self) private var access

    enum AppTab: Hashable {
        case today, history, settings
    }

    var body: some View {
        TabView(selection: $tab) {
            Tab("Today", systemImage: "circle.dotted", value: AppTab.today) {
                TodayView()
            }
            Tab("History", systemImage: "chart.bar", value: AppTab.history) {
                HistoryView { tab = .today }
            }
            Tab("Settings", systemImage: "gearshape", value: AppTab.settings) {
                SettingsView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        // Rebuild every screen when the colour scheme changes, so they all pick up the new accent.
        .id(accentTheme)
        .tint(Theme.accent)
        .preferredColorScheme(AppAppearance(rawValue: appearance)?.colorScheme)
        .fullScreenCover(isPresented: Binding(get: { !hasCompletedOnboarding }, set: { _ in })) {
            OnboardingView { hasCompletedOnboarding = true }
                .environment(access)
        }
        .sheet(isPresented: $showingPaywall) {
            PaywallView().environment(access)
        }
        // stillfast://unlock comes from widgets when the trial is over or not started.
        .onOpenURL { url in
            model.reload()
            if url.host() == "unlock" { showingPaywall = true }
        }
    }
}
