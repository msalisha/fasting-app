import SwiftUI

/// A short message that slides in, optionally with Undo, and disappears by itself.
/// Used instead of "Are you sure?" dialogs: act straight away, offer a way back.
struct ToastMessage: Identifiable {
    let id = UUID()
    let text: String
    var undo: (() -> Void)? = nil
}

private struct ToastModifier: ViewModifier {
    @Binding var message: ToastMessage?
    let edge: VerticalEdge

    func body(content: Content) -> some View {
        content
            .overlay(alignment: edge == .top ? .top : .bottom) {
                if let message {
                    toast(message)
                        .transition(.move(edge: edge == .top ? .top : .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.35), value: message?.id)
    }

    private func toast(_ message: ToastMessage) -> some View {
        HStack(spacing: 12) {
            Text(message.text)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
            Spacer(minLength: 8)
            if let undo = message.undo {
                Button("Undo") {
                    undo()
                    self.message = nil
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.s)
        .task(id: message.id) {
            AccessibilityNotification.Announcement(message.text).post()
            try? await Task.sleep(for: .seconds(6))
            if self.message?.id == message.id {
                self.message = nil
            }
        }
    }
}

extension View {
    /// Shows `message` as a glass toast at the top or bottom edge for six seconds.
    func toast(_ message: Binding<ToastMessage?>, edge: VerticalEdge = .bottom) -> some View {
        modifier(ToastModifier(message: message, edge: edge))
    }
}
