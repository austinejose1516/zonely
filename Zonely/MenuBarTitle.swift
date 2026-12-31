import AppKit

/// One favourite in the menu bar: the flag, the time and a small "am".
struct MenuBarTime: Equatable {
    let label: String
    let digits: String
    let suffix: String?
}

/// The times next to each other, with a thin line between them.
enum MenuBarTitle {
    private static let lineGap: CGFloat = 8
    private static let suffixGap: CGFloat = 1.5
    /// Puts the line in the middle of the digits.
    private static let lineLift: CGFloat = 1.5

    static func text(for times: [MenuBarTime]) -> NSAttributedString {
        let size = NSFont.menuBarFont(ofSize: 0).pointSize
        let digitFont = NSFont.monospacedDigitSystemFont(ofSize: size, weight: .medium)
        let suffixFont = NSFont.systemFont(ofSize: size * 0.74, weight: .semibold)
        let title = NSMutableAttributedString()
        // `.kern` adds the space after a letter. The label colours follow a light or dark menu bar.
        func add(_ text: String, _ font: NSFont, _ color: NSColor = .labelColor, spaceAfter: CGFloat = 0) {
            guard let last = text.last else { return }
            title.append(NSAttributedString(string: String(text.dropLast()), attributes: [.font: font, .foregroundColor: color]))
            title.append(NSAttributedString(string: String(last), attributes: [.font: font, .foregroundColor: color, .kern: spaceAfter]))
        }
        for (index, time) in times.enumerated() {
            if index > 0 {
                let start = title.length
                add("|", .systemFont(ofSize: size, weight: .ultraLight), .secondaryLabelColor, spaceAfter: lineGap)
                title.addAttribute(.baselineOffset, value: lineLift, range: NSRange(location: start, length: 1))
            }
            let endGap = index < times.count - 1 ? lineGap : 0
            add(time.label + " ", digitFont)
            add(time.digits, digitFont, spaceAfter: time.suffix == nil ? endGap : suffixGap)
            if let suffix = time.suffix { add(suffix, suffixFont, spaceAfter: endGap) }
        }
        return title
    }
}
