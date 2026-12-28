import Foundation
import Observation
import StoreKit
import FastingCore

/// The 7-day free trial and the one-time unlock, through the App Store.
///
/// Apple's rule for trials in apps without subscriptions: a free in-app purchase named "7-Day Trial"
/// starts the trial, and a paid one unlocks the app for good. Both belong to the person's Apple ID,
/// so deleting and reinstalling the app doesn't restart the trial.
@Observable
@MainActor
final class AccessStore {
    static let trialID = "com.alishasutcliffe.stillfast.trial7"
    static let fullID = "com.alishasutcliffe.stillfast.full"

    private(set) var state: AccessState = AccessCache.load()
    private(set) var products: [String: Product] = [:]
    private(set) var isWorking = false
    var errorMessage: String?

    @ObservationIgnored private var updates: Task<Void, Never>?

    init() {
        // Purchases made elsewhere (another device, Ask to Buy, a refund) arrive here.
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await self?.refresh()
            }
        }
        Task { [weak self] in
            await self?.loadProducts()
            await self?.refresh()
        }
    }

    /// The state right now (a trial that has just run out counts as over).
    var current: AccessState { state.evaluated(at: .now) }
    var canStartFasts: Bool { current.canStartFasts }

    var fullPrice: String { products[Self.fullID]?.displayPrice ?? "$4.99" }

    func loadProducts() async {
        guard let list = try? await Product.products(for: [Self.trialID, Self.fullID]) else { return }
        products = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
    }

    /// Re-reads what this Apple ID owns and tells widgets, reminders and the watch if it changed.
    func refresh() async {
        var trialStart: Date?
        var ownsFull = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.revocationDate == nil else { continue }
            switch transaction.productID {
            case Self.fullID: ownsFull = true
            case Self.trialID: trialStart = transaction.originalPurchaseDate
            default: break
            }
        }
        let newState = AccessState.resolve(trialStart: trialStart, ownsFull: ownsFull, now: .now)
        let changed = newState != state.evaluated(at: .now)
        state = newState
        AccessCache.save(newState)
        if changed {
            FastStore.refreshSurfaces(with: FastStore.load())
        }
    }

    func startTrial() async { await buy(Self.trialID) }
    func unlock() async { await buy(Self.fullID) }

    func restore() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await AppStore.sync()
        } catch {
            errorMessage = "Couldn't reach the App Store. Check your connection and try again."
        }
        await refresh()
    }

    private func buy(_ id: String) async {
        if products[id] == nil { await loadProducts() }
        guard let product = products[id] else {
            errorMessage = "The App Store isn't available right now. Please try again later."
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                } else {
                    errorMessage = "The purchase couldn't be verified."
                }
            case .pending:
                errorMessage = "The purchase is waiting for approval."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        await refresh()
    }
}
