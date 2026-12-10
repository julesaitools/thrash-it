import SwiftUI

enum Theme {
    static let keep = Color(red: 0.20, green: 0.78, blue: 0.42)      // fresh green
    static let trash = Color(red: 1.00, green: 0.36, blue: 0.37)     // coral red
    static let flame = Color(red: 1.00, green: 0.58, blue: 0.10)     // streak orange
    static let accent = Color(red: 0.42, green: 0.36, blue: 0.91)    // violet
    static let cardRadius: CGFloat = 28
}

extension Font {
    static func rounded(_ style: Font.TextStyle, weight: Font.Weight = .bold) -> Font {
        .system(style, design: .rounded, weight: weight)
    }
}

/// A chunky, playful button with a "3D" bottom edge that presses down.
struct ChunkyButtonStyle: ButtonStyle {
    var color: Color = Theme.accent
    var foreground: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.rounded(.headline))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(color)
                        .brightness(-0.18)
                        .offset(y: pressed ? 0 : 4)
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(color)
                }
            }
            .offset(y: pressed ? 4 : 0)
            .padding(.bottom, 4)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: pressed)
    }
}

/// Round icon buttons under the swipe deck.
struct CircleIconButtonStyle: ButtonStyle {
    var color: Color
    var size: CGFloat = 68

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.38, weight: .heavy))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(Circle().fill(.white))
            .overlay(Circle().strokeBorder(color.opacity(0.35), lineWidth: 2))
            .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Small capsule label, e.g. "Screenshot" or "Video 0:04".
struct Badge: View {
    let text: String
    let systemImage: String

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.rounded(.caption, weight: .semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.ultraThinMaterial, in: Capsule())
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
    }
}

extension Int64 {
    var formattedBytes: String {
        ByteCountFormatter.string(fromByteCount: self, countStyle: .file)
    }
}

extension TimeInterval {
    var clockString: String {
        let seconds = Int(self.rounded())
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
