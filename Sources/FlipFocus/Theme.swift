import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

enum Theme {
    static let background = Color(hex: 0x0C0C0E)
    static let panelTop = Color(hex: 0x1D1E21)
    static let panelBottom = Color(hex: 0x131416)
    static let cardTop = Color(hex: 0x2A2B2F)
    static let cardMid = Color(hex: 0x232427)
    static let cardBottom = Color(hex: 0x1B1C1F)
    static let ink = Color(hex: 0xEDE8DD)
    static let muted = Color(hex: 0x8B8B92)
    static let faint = Color(hex: 0x3A3B40)
    static let hinge = Color(hex: 0x09090A)

    static let orange = Color(hex: 0xE8793A)
    static let shortBreak = Color(hex: 0x3FBF8A)
    static let longBreak = Color(hex: 0x4CA3F6)
}

/// Button style that scales down on press with a springy release.
struct PressableStyle: ButtonStyle {
    var scale: CGFloat = 0.9
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
    }
}
