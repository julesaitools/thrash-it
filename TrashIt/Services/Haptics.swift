import UIKit

enum Haptics {
    static func swipe(keep: Bool) {
        UIImpactFeedbackGenerator(style: keep ? .medium : .rigid).impactOccurred()
    }

    static func threshold() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.7)
    }

    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
