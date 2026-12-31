import AppKit

/// Everything the app keeps between launches.
struct SavedState: Codable {
    static let key = "state"

    var home = Place.defaultHome
    var places = Place.defaults
    var is24Hour = false
    var theme = Theme.system
    /// Nil in the settings of version 0.3.0 and before. It must stay optional, or those settings are lost.
    var backdrop: Backdrop?
    var sort = SortOrder.mine
    var shortcut = Shortcut.none
}

enum Theme: String, Codable, CaseIterable {
    case system = "Same as macOS"
    case light = "Light"
    case dark = "Dark"

    var appearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

enum SortOrder: String, Codable, CaseIterable {
    /// The saved word is from version 0.3.0 and before. Another word would reset all settings.
    case mine = "Order added"
    case time = "Time difference"
    case name = "Name"

    var label: String { self == .mine ? "My order" : rawValue }
}
