import AppKit

/// Everything the app keeps between launches.
struct SavedState: Codable {
    static let key = "state"

    var home = Place.defaultHome
    var places = Place.defaults
    var is24Hour = false
    var theme = Theme.system
    var sort = SortOrder.added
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
    case added = "Order added"
    case time = "Time difference"
    case name = "Name"
}
