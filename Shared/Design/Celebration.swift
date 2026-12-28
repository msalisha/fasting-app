import SwiftUI
import FastingCore

/// What a celebration shows.
struct Celebration: Identifiable, Equatable {
    let id = UUID()
    let symbol: String
    let title: String
    let subtitle: String

    init(_ milestone: Milestone) {
        symbol = milestone.symbol
        title = milestone.title
        subtitle = milestone.subtitle
    }
}

/// A calm celebration: soft particles in the accent colour drift outwards and fade, and a glass card
/// with the milestone appears for a few seconds. Under Reduce Motion the card simply fades in.
private struct CelebrationModifier: ViewModifier {
    @Binding var item: Celebration?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                if let item {
                    ZStack {
                        if !reduceMotion {
                            ParticleBurst(color: Theme.accent)
                                .allowsHitTesting(false)
                        }
                        card(item)
                    }
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.92).combined(with: .opacity))
                    .id(item.id)
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(duration: 0.5, bounce: 0.3), value: item?.id)
            .sensoryFeedback(.success, trigger: item?.id) { _, new in new != nil }
    }

    private func card(_ item: Celebration) -> some View {
        VStack(spacing: 8) {
            Image(systemName: item.symbol)
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .symbolEffect(.bounce, options: .nonRepeating, value: item.id)
                .padding(.bottom, 2)
            Text(item.title)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            Text(item.subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .frame(maxWidth: 300)
        .glassEffect(.regular, in: .rect(cornerRadius: 30))
        .contentShape(Rectangle())
        .onTapGesture { self.item = nil }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Dismisses")
        .task(id: item.id) {
            AccessibilityNotification.Announcement("\(item.title). \(item.subtitle)").post()
            try? await Task.sleep(for: .seconds(3.5))
            if self.item?.id == item.id { self.item = nil }
        }
    }
}

/// Soft dots that drift out from the centre and fade over about two seconds, then stop drawing.
private struct ParticleBurst: View {
    let color: Color
    @State private var start = Date.now

    private let count = 28
    private let duration = 1.9

    var body: some View {
        TimelineView(.animation(paused: Date.now.timeIntervalSince(start) > duration)) { context in
            Canvas { canvas, size in
                let t = context.date.timeIntervalSince(start) / duration
                guard t < 1 else { return }
                let eased = 1 - pow(1 - t, 3)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let reach = min(size.width, size.height) * 0.42
                for i in 0..<count {
                    // Fixed, uneven spread so it looks natural but is the same every time.
                    let angle = Double(i) / Double(count) * 2 * .pi + Double((i * 37) % 11) * 0.05
                    let distance = reach * (0.45 + Double((i * 53) % 10) / 18) * eased
                    let radius = 3 + Double((i * 29) % 4)
                    let point = CGPoint(x: center.x + cos(angle) * distance,
                                        y: center.y + sin(angle) * distance - 30 * eased)
                    let rect = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
                    canvas.opacity = (1 - t) * 0.85
                    canvas.fill(Path(ellipseIn: rect), with: .color(color))
                }
            }
        }
        .onAppear { start = .now }
    }
}

extension View {
    /// Shows a calm celebration whenever `item` is set; it clears itself after a few seconds.
    func celebration(_ item: Binding<Celebration?>) -> some View {
        modifier(CelebrationModifier(item: item))
    }
}
