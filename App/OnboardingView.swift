import SwiftUI
import FastingCore

/// Shown once on first launch.
struct OnboardingView: View {
    var onFinish: () -> Void
    @Environment(AccessStore.self) private var access
    @State private var page = 0
    @State private var ringProgress = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Page {
        let symbol: String
        let title: String
        let text: String
    }

    private let pages = [
        Page(symbol: "leaf", title: "Fasting, kept simple",
             text: "Pick a goal, tap start, and Stillfast keeps time. End your fast whenever you're ready."),
        Page(symbol: "lock.iphone", title: "Always in view",
             text: "Add the Stillfast widget to your Lock Screen to see your fast at a glance, and start or stop with one tap."),
        Page(symbol: "heart.text.square", title: "A note on health",
             text: FastingStage.disclaimer),
    ]

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { index in
                    pageView(pages[index]).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            VStack(spacing: 10) {
                Button {
                    if page < pages.count - 1 {
                        withAnimation { page += 1 }
                    } else if access.current == .notStarted {
                        Task {
                            await access.startTrial()
                            onFinish()
                        }
                    } else {
                        onFinish()
                    }
                } label: {
                    Text(page < pages.count - 1 ? "Continue"
                         : access.current == .notStarted ? "Start 7-day free trial" : "Get started")
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(Theme.onAccent)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(access.isWorking)

                if page == pages.count - 1 && access.current == .notStarted {
                    Text("Free for 7 days, then \(access.fullPrice) once. No subscription.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Not now", action: onFinish)
                        .font(.subheadline)
                }
            }
            .padding(.horizontal, Theme.Space.l)
            .padding(.bottom, Theme.Space.l)
        }
        .tint(Theme.accent)
        .background(Theme.background)
        .interactiveDismissDisabled()
        .onAppear {
            // The ring fills once, like a fast reaching its goal.
            if reduceMotion {
                ringProgress = 0.72
            } else {
                withAnimation(.easeInOut(duration: 1.6).delay(0.3)) { ringProgress = 0.72 }
            }
        }
    }

    private func pageView(_ page: Page) -> some View {
        ScrollView {
            VStack(spacing: Theme.Space.m) {
                ZStack {
                    if page.symbol == "leaf" {
                        ProgressRing(progress: ringProgress, lineWidth: 10)
                    }
                    Image(systemName: page.symbol)
                        .font(.system(size: page.symbol == "leaf" ? 44 : 56, weight: .light))
                        .foregroundStyle(Theme.accent)
                }
                .frame(width: 150, height: 150)
                .padding(.top, 60)
                .padding(.bottom, Theme.Space.s)
                .accessibilityHidden(true)
                Text(page.title)
                    .font(.title.weight(.semibold))
                    .multilineTextAlignment(.center)
                Text(page.text)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Theme.Space.xl)
            .padding(.bottom, 60)
        }
    }
}
