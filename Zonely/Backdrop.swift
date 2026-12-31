import SwiftUI

/// What sits behind the text of the panel. Each one has a light and a dark look.
enum Backdrop: String, Codable, CaseIterable {
    case frosted = "Frosted glass"
    case clear = "Clear glass"
    case solid = "Solid"
    case ocean = "Ocean"
    case dusk = "Dusk"
    case forest = "Forest"
    case rose = "Rose"

    static let plain: [Backdrop] = [.frosted, .clear, .solid]
    static let gradients: [Backdrop] = [.ocean, .dusk, .forest, .rose]

    /// From the top left to the bottom right. Empty for the plain ones.
    /// Light colours stay pale and dark colours stay deep, so the small text is easy to read.
    func gradient(isDark: Bool) -> [UInt32] {
        switch self {
        case .frosted, .clear, .solid: []
        case .ocean: isDark ? [0x0F2A47, 0x0E3F4C] : [0xD3E6FB, 0xCFF1EC]
        case .dusk: isDark ? [0x2A2350, 0x4B2740] : [0xE3DCFB, 0xFFE3D3]
        case .forest: isDark ? [0x12332B, 0x2B3A1F] : [0xD5F0DF, 0xF0F2CF]
        case .rose: isDark ? [0x46203A, 0x33234F] : [0xFCDDE6, 0xEBDDFA]
        }
    }
}

/// Fills the glass, behind the text.
struct BackdropView: View {
    /// Enough colour to hide the shapes of the desktop, but still soft like glass.
    private static let frost = 0.72

    let backdrop: Backdrop
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Layout.corner)
        switch backdrop {
        case .clear: EmptyView()
        case .frosted: shape.fill(Color(nsColor: .windowBackgroundColor).opacity(Self.frost))
        case .solid: shape.fill(Color(nsColor: .windowBackgroundColor))
        case .ocean, .dusk, .forest, .rose:
            let colors = backdrop.gradient(isDark: colorScheme == .dark).map(Color.init(hex:))
            shape.fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
        }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
