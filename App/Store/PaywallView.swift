import SwiftUI
import FastingCore

/// Start the free trial, or unlock Stillfast for good with a one-time purchase.
struct PaywallView: View {
    @Environment(AccessStore.self) private var access
    @Environment(\.dismiss) private var dismiss

    private let features: [(symbol: String, color: Color, text: String)] = [
        ("timer", Theme.accent, "Unlimited fasts with any goal"),
        ("lock.iphone", .blue, "Widgets, Live Activity and the Lock Screen button"),
        ("applewatch", .gray, "Apple Watch app and complications"),
        ("calendar", .indigo, "Schedules and reminders"),
        ("heart.fill", .pink, "Weight from Apple Health beside your fasts"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Space.l) {
                    header

                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(features, id: \.text) { feature in
                            Label {
                                Text(feature.text)
                            } icon: {
                                SettingsIcon(symbol: feature.symbol, color: feature.color)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()

                    actions

                    VStack(spacing: 6) {
                        Text("One-time purchase. No subscription. Your history stays yours either way.")
                            .multilineTextAlignment(.center)
                        HStack(spacing: 16) {
                            Link("Privacy Policy", destination: Links.privacy)
                            Link("Support", destination: Links.support)
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
                .padding(Theme.Space.m)
            }
            .background(Theme.background)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Close")
                }
            }
            .alert("Something went wrong", isPresented: Binding(
                get: { access.errorMessage != nil },
                set: { if !$0 { access.errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(access.errorMessage ?? "")
            }
            .onChange(of: access.current) { _, state in
                if state == .full || (state != .notStarted && state.canStartFasts) { dismiss() }
            }
        }
        .tint(Theme.accent)
        .presentationDetents([.large])
    }

    @ViewBuilder
    private var header: some View {
        VStack(spacing: Theme.Space.s) {
            ZStack {
                ProgressRing(progress: 0.72, lineWidth: 8)
                Image(systemName: "leaf.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Theme.accent)
            }
            .frame(width: 88, height: 88)
            .accessibilityHidden(true)

            Text(title)
                .font(.title.weight(.bold))
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, Theme.Space.l)
    }

    private var title: String {
        switch access.current {
        case .notStarted: "Try Stillfast free for 7 days"
        case .trial: "Keep Stillfast for good"
        case .expired: "Your free trial has ended"
        case .full: "You own Stillfast"
        }
    }

    private var subtitle: String {
        switch access.current {
        case .notStarted:
            "Everything is included in the trial. After 7 days, unlock it once for \(access.fullPrice)."
        case .trial:
            "\(access.current.trialDaysLeft(at: .now) ?? 1) days left in your trial. Unlock now for \(access.fullPrice) and keep everything."
        case .expired:
            "Unlock Stillfast once for \(access.fullPrice) to start new fasts. Your history is still here."
        case .full:
            "Thank you for supporting Stillfast."
        }
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 12) {
            switch access.current {
            case .notStarted:
                primaryButton("Start 7-day free trial") { await access.startTrial() }
                Button("Or unlock now for \(access.fullPrice)") { Task { await access.unlock() } }
                    .font(.subheadline.weight(.medium))
            case .trial, .expired:
                primaryButton("Unlock for \(access.fullPrice)") { await access.unlock() }
            case .full:
                EmptyView()
            }

            if access.current != .full {
                Button("Restore Purchases") { Task { await access.restore() } }
                    .font(.subheadline)
            }
        }
        .disabled(access.isWorking)
        .overlay {
            if access.isWorking { ProgressView() }
        }
    }

    private func primaryButton(_ title: String, action: @escaping () async -> Void) -> some View {
        Button {
            Task { await action() }
        } label: {
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
        .tint(Theme.accent)
    }
}
