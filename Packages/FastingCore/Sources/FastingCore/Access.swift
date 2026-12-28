import Foundation

/// Whether the person can use everything: during the 7-day free trial, or after buying Stillfast.
/// After the trial they keep their history and can end a running fast (a "soft lock"),
/// but starting new fasts needs the one-time purchase.
public enum AccessState: Codable, Equatable, Sendable {
    /// The free trial hasn't been started yet.
    case notStarted
    case trial(endsAt: Date)
    case expired
    case full

    public static let trialDays = 7

    /// Works out the state from the App Store purchases.
    /// - Parameters:
    ///   - trialStart: when the free "7-Day Trial" item was first obtained, if ever.
    ///   - ownsFull: whether the paid unlock is owned.
    public static func resolve(trialStart: Date?, ownsFull: Bool, now: Date) -> AccessState {
        if ownsFull { return .full }
        guard let trialStart else { return .notStarted }
        return AccessState.trial(endsAt: trialStart.addingTimeInterval(Double(trialDays) * 86_400)).evaluated(at: now)
    }

    /// The same state, with a trial that has run out turned into `.expired`.
    public func evaluated(at now: Date) -> AccessState {
        if case .trial(let endsAt) = self, !now.isBefore(endsAt) { return .expired }
        return self
    }

    /// Starting fasts (and widgets, reminders, the watch, Live Activity) needs this.
    public var canStartFasts: Bool {
        switch self {
        case .trial, .full: true
        case .notStarted, .expired: false
        }
    }

    /// Whole days left in the trial, rounded up ("1 day left" on the last day); nil outside a trial.
    public func trialDaysLeft(at now: Date) -> Int? {
        guard case .trial(let endsAt) = evaluated(at: now) else { return nil }
        return max(1, Int((endsAt.timeIntervalSince(now) / 86_400).rounded(.up)))
    }
}
