import SwiftUI

@main
struct StillfastWatchApp: App {
    @State private var model = WatchModel()

    var body: some Scene {
        WindowGroup {
            WatchHomeView()
                .environment(model)
        }
    }
}
