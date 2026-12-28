import Foundation
import HealthKit
import Observation

/// One weight reading from Apple Health, in the person's preferred unit.
struct WeightPoint: Identifiable, Equatable {
    let id: UUID
    let date: Date
    let value: Double
}

/// Reads and saves body weight in Apple Health. Nothing leaves the device.
@Observable
@MainActor
final class WeightStore {
    enum Status { case loading, unavailable, ready }

    private(set) var status: Status = .loading
    private(set) var points: [WeightPoint] = []
    private(set) var unit: HKUnit = .gramUnit(with: .kilo)

    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private let type = HKQuantityType(.bodyMass)

    /// "kg" or "lb".
    var unitLabel: String { unit == .pound() ? "lb" : unit.unitString }

    var latest: WeightPoint? { points.last }

    /// Change over the last 30 days, from the first reading in that window to the latest.
    var thirtyDayChange: Double? {
        guard let latest,
              let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: .now),
              let first = points.first(where: { $0.date.timeIntervalSince(cutoff) >= 0 }),
              first.id != latest.id
        else { return nil }
        return latest.value - first.value
    }

    /// Asks for permission (only the first time; iOS remembers) and loads the last 90 days.
    func start() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            status = .unavailable
            return
        }
        try? await store.requestAuthorization(toShare: [type], read: [type])
        if let units = try? await store.preferredUnits(for: [type]), let preferred = units[type] {
            unit = preferred
        }
        await load()
    }

    func load() async {
        let start = Calendar.current.date(byAdding: .day, value: -90, to: .now) ?? .now
        let predicate = HKQuery.predicateForSamples(withStart: start, end: nil)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)])
        let samples = (try? await descriptor.result(for: store)) ?? []
        points = samples.map { WeightPoint(id: $0.uuid, date: $0.startDate, value: $0.quantity.doubleValue(for: unit)) }
        status = .ready
    }

    func log(_ value: Double, at date: Date) async throws {
        let sample = HKQuantitySample(type: type, quantity: HKQuantity(unit: unit, doubleValue: value), start: date, end: date)
        try await store.save(sample)
        await load()
    }
}
