import Foundation
import Observation
import SwiftUI
import WatchConnectivity
import WatchKit
import WidgetKit
import FastingCore

/// The watch's state. Changes show immediately (even without the phone) and are sent to the phone,
/// which applies them with the original times and sends back the confirmed state.
@Observable
@MainActor
final class WatchModel {
    private(set) var state = WatchStateStore.load()

    init() {
        WatchSession.shared.onState = { [weak self] newState, isReply in
            Task { @MainActor in self?.receive(newState, isReply: isReply) }
        }
        WatchSession.shared.activate()
    }

    var accent: Color { WatchTheme.accent(state.accentTheme) }

    func start() {
        let now = Date.now
        state.activeStart = now
        state.activeGoalSeconds = state.defaultGoalSeconds
        commit(at: now)
        WKInterfaceDevice.current().play(.start)
        WatchSession.shared.send(.start(at: now, goalSeconds: state.defaultGoalSeconds))
    }

    func end() {
        let now = Date.now
        if let start = state.activeStart {
            state.lastFastEnd = now
            state.lastFastSeconds = max(0, now.timeIntervalSince(start))
        }
        state.activeStart = nil
        commit(at: now)
        WKInterfaceDevice.current().play(.success)
        WatchSession.shared.send(.end(at: now))
    }

    func setGoal(_ seconds: TimeInterval) {
        let goal = CustomDuration.clamp(seconds)
        state.defaultGoalSeconds = goal
        if state.isFasting { state.activeGoalSeconds = goal }
        commit(at: .now)
        WKInterfaceDevice.current().play(.click)
        WatchSession.shared.send(.setGoal(seconds: goal))
    }

    /// A snapshot from the phone. A direct reply to a command is always the truth (the phone may
    /// have refused it, e.g. a fast was already running). Background updates are ignored if they
    /// are older than what the watch already shows.
    private func receive(_ newState: WatchState, isReply: Bool) {
        guard isReply || !newState.updatedAt.isBefore(state.updatedAt) else { return }
        state = newState
        WatchStateStore.save(state)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func commit(at date: Date) {
        state.updatedAt = date
        WatchStateStore.save(state)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// The watch side of the WatchConnectivity link.
final class WatchSession: NSObject, WCSessionDelegate {
    static let shared = WatchSession()

    /// The state, and whether it is the phone's direct reply to a command.
    var onState: ((WatchState, Bool) -> Void)?

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Instant when the phone is reachable; otherwise queued and delivered when it is.
    func send(_ command: WatchCommand) {
        guard let data = WatchSync.encode(command) else { return }
        let message: [String: Any] = [WatchSync.commandKey: data]
        let session = WCSession.default
        if session.activationState == .activated, session.isReachable {
            session.sendMessage(message, replyHandler: { [weak self] reply in
                self?.handle(reply, isReply: true)
            }, errorHandler: { _ in
                session.transferUserInfo(message)
            })
        } else {
            session.transferUserInfo(message)
        }
    }

    private func handle(_ dictionary: [String: Any], isReply: Bool = false) {
        if let state = WatchSync.decode(WatchState.self, from: dictionary, key: WatchSync.stateKey) {
            onState?(state, isReply)
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        handle(session.receivedApplicationContext)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handle(applicationContext)
    }
}
