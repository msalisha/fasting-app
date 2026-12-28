import Foundation

/// Something worth celebrating when a fast ends or reaches its goal.
public enum Milestone: Equatable, Sendable {
    case goalReached(TimeInterval)
    case firstFast
    case longestFast(TimeInterval)
    case streak(Int)

    /// Streak lengths that are celebrated, each once on the way up.
    public static let streakLevels = [3, 7, 14, 30, 50, 100]

    public var title: String {
        switch self {
        case .goalReached: "Goal reached"
        case .firstFast: "First fast complete"
        case .longestFast: "New personal best"
        case .streak(let count): "\(count)-fast streak"
        }
    }

    public var subtitle: String {
        switch self {
        case .goalReached(let goal): "You've fasted for \(Format.goal(seconds: goal)). Well done."
        case .firstFast: "The first of many. Nicely done."
        case .longestFast(let length): "Your longest fast yet: \(Format.hoursMinutes(length))."
        case .streak(let count): "Goal met \(count) fasts in a row."
        }
    }

    /// SF Symbol name.
    public var symbol: String {
        switch self {
        case .goalReached: "checkmark.seal.fill"
        case .firstFast: "leaf.fill"
        case .longestFast: "trophy.fill"
        case .streak: "flame.fill"
        }
    }

    /// The single best milestone for a fast that has just ended, or nil for an ordinary fast.
    /// `history` is every fast before it ended (the finished fast may be in it, still running).
    /// Priority: personal best, then streak, then first fast.
    public static func earned(byEnding finished: Fast, before history: [Fast]) -> Milestone? {
        let earlier = history.filter { !$0.isActive && $0.id != finished.id }
        guard !earlier.isEmpty else { return .firstFast }

        let length = finished.duration()
        let previousLongest = earlier.map { $0.duration() }.max() ?? 0
        if length >= previousLongest + 60 {
            return .longestFast(length)
        }

        if finished.metGoal() {
            let streak = FastingInsights(fasts: earlier).streak + 1
            if streakLevels.contains(streak) {
                return .streak(streak)
            }
        }
        return nil
    }
}
