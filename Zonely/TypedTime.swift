import Foundation

/// Reads a time that the user types: "3", "3pm", "3:07 pm", "307pm", "15:07".
enum TypedTime {
    /// The next moment, from `now`, when a clock in `zone` shows the typed time. Nil when the text is not a time.
    static func next(_ text: String, after now: Date, in zone: TimeZone, is24Hour: Bool) -> Date? {
        let pattern = /^(\d{1,2})(?:[:. ]?(\d{2}))?\s*(am|pm|a|p)?$/
        let cleaned = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard let match = cleaned.wholeMatch(of: pattern), let hour = Int(match.1) else { return nil }
        let minute = match.2.flatMap { Int($0) } ?? 0
        guard minute < 60, hour < 24 else { return nil }

        let hours: [Int]
        if let half = match.3 {
            guard (1...12).contains(hour) else { return nil }
            hours = [hour % 12 + (half.hasPrefix("p") ? 12 : 0)]
        } else if is24Hour || hour > 12 || match.1.hasPrefix("0") {
            hours = [hour]
        } else {
            hours = [hour % 12, hour % 12 + 12] // no am or pm: the one that comes first
        }

        let start = now.flooredToMinute
        let today = WallTime(start, in: zone).day
        return hours
            .flatMap { hour in [today, today + 1].map { WallTime.date(day: $0, hour: hour, minute: minute, in: zone) } }
            .filter { $0 >= start }
            .min()
    }
}
