import Foundation
import FastingCore

/// The last known trial/purchase state, kept in the App Group so the widgets, intents, reminders and
/// watch link can check it without asking the App Store. The app's `AccessStore` keeps it up to date.
enum AccessCache {
    private static let key = "accessState"

    static func load(at now: Date = .now) -> AccessState {
        guard let data = AppGroup.defaults.data(forKey: key),
              let state = try? JSONDecoder().decode(AccessState.self, from: data)
        else { return .notStarted }
        return state.evaluated(at: now)
    }

    static func save(_ state: AccessState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        AppGroup.defaults.set(data, forKey: key)
    }

    static var canStartFasts: Bool { load().canStartFasts }
}

/// Web pages the app links to.
enum Links {
    static let support = URL(string: "https://msalisha.github.io/stillfast-site/")!
    static let privacy = URL(string: "https://msalisha.github.io/stillfast-site/privacy.html")!
}
