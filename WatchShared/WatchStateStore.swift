import Foundation
import SwiftUI

/// The watch's copy of the latest state, in the watch's App Group so the complications can read it.
enum WatchStateStore {
    private static let key = "watchState"

    private static let defaults: UserDefaults = {
        let id = Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String ?? "group.com.alishasutcliffe.stillfast"
        return UserDefaults(suiteName: id) ?? .standard
    }()

    static func load() -> WatchState {
        guard let data = defaults.data(forKey: key),
              let state = try? JSONDecoder().decode(WatchState.self, from: data)
        else { return .empty }
        return state
    }

    static func save(_ state: WatchState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: key)
    }
}

/// The watch is always dark, so it uses the dark-mode shade of the colour chosen on the phone.
enum WatchTheme {
    static func accent(_ raw: String) -> Color {
        switch raw {
        case "ocean": Color(red: 0.47, green: 0.72, blue: 0.90)
        case "lavender": Color(red: 0.71, green: 0.66, blue: 0.93)
        case "rose": Color(red: 0.93, green: 0.60, blue: 0.68)
        case "graphite": Color(red: 0.78, green: 0.80, blue: 0.83)
        default: Color(red: 0.56, green: 0.78, blue: 0.67)
        }
    }
}
