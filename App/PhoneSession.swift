import Foundation
import WatchConnectivity
import FastingCore

/// The iPhone side of the Watch connection: sends the watch the latest state after every change,
/// and applies start/end/goal commands from the watch.
final class PhoneSession: NSObject, WCSessionDelegate {
    static let shared = PhoneSession()

    /// Called after a watch command changed the data, so the phone's screen can refresh.
    var onChange: (() -> Void)?

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Sends the current state to the watch. Only the latest one is kept if the watch is away.
    func push(_ data: FastingData) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
              let payload = WatchSync.encode(Self.state(from: data))
        else { return }
        try? session.updateApplicationContext([WatchSync.stateKey: payload])
    }

    static func state(from data: FastingData) -> WatchState {
        let active = data.activeFast
        let last = data.lastCompletedFast
        let schedule = ScheduleStore.load()
        return WatchState(
            activeStart: active?.start,
            activeGoalSeconds: active?.goalSeconds ?? data.goalSeconds,
            defaultGoalSeconds: data.goalSeconds,
            lastFastEnd: last?.end,
            lastFastSeconds: last?.duration(),
            nextScheduledStart: schedule.isEnabled ? schedule.nextStart(after: .now) : nil,
            accentTheme: AccentTheme.current.rawValue,
            updatedAt: .now,
            isLocked: !AccessCache.canStartFasts)
    }

    // MARK: WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated else { return }
        DispatchQueue.main.async { self.push(FastStore.load()) }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // Happens when the user switches to another watch; reconnect to the new one.
        session.activate()
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async { self.push(FastStore.load()) }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                 replyHandler: @escaping ([String: Any]) -> Void) {
        // Starting a fast also starts the Live Activity, which must happen on the main thread.
        DispatchQueue.main.async {
            let data = self.apply(message)
            var reply: [String: Any] = [:]
            reply[WatchSync.stateKey] = WatchSync.encode(Self.state(from: data))
            replyHandler(reply)
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        DispatchQueue.main.async { _ = self.apply(message) }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        DispatchQueue.main.async { _ = self.apply(userInfo) }
    }

    /// Applies a watch command. Times are never in the future; FastStore ignores a start while
    /// a fast is running and never ends a fast before it started.
    private func apply(_ message: [String: Any]) -> FastingData {
        guard let command = WatchSync.decode(WatchCommand.self, from: message, key: WatchSync.commandKey) else {
            return FastStore.load()
        }
        switch command {
        case .start(let at, let goalSeconds):
            FastStore.startFast(at: Date.earlier(at, .now), goalSeconds: CustomDuration.clamp(goalSeconds))
        case .end(let at):
            FastStore.endFast(at: Date.earlier(at, .now))
        case .setGoal(let seconds):
            let goal = CustomDuration.clamp(seconds)
            FastStore.mutate { data in
                data.goalSeconds = goal
                if let i = data.fasts.firstIndex(where: \.isActive) {
                    data.fasts[i].goalSeconds = goal
                }
            }
        }
        onChange?()
        return FastStore.load()
    }
}
