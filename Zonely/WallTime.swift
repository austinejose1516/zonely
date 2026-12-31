import Foundation

/// What a clock on the wall shows in one time zone at one moment.
struct WallTime: Equatable {
    static let secondsPerDay = 86_400

    /// Days since 1 January 1970, counted in this time zone.
    let day: Int
    let hour: Int
    let minute: Int
    let offset: Int
    var weekday: Int { TimeText.weekdayIndex(day) }

    init(_ date: Date, in zone: TimeZone) {
        offset = zone.secondsFromGMT(for: date)
        let seconds = Int(date.timeIntervalSince1970.rounded(.down)) + offset
        day = Int((Double(seconds) / Double(Self.secondsPerDay)).rounded(.down))
        let secondOfDay = seconds - day * Self.secondsPerDay
        hour = secondOfDay / 3600
        minute = secondOfDay % 3600 / 60
    }

    /// The moment when a clock in `zone` shows this day, hour and minute.
    static func date(day: Int, hour: Int, minute: Int, in zone: TimeZone) -> Date {
        let asGMT = Date(timeIntervalSince1970: Double(day * secondsPerDay + hour * 3600 + minute * 60))
        // The offset can change on that day (summer time), so check it once more at the result.
        let guess = asGMT.addingTimeInterval(-Double(zone.secondsFromGMT(for: asGMT)))
        return asGMT.addingTimeInterval(-Double(zone.secondsFromGMT(for: guess)))
    }
}

extension Date {
    var flooredToMinute: Date {
        Date(timeIntervalSince1970: (timeIntervalSince1970 / 60).rounded(.down) * 60)
    }
}

enum TimeText {
    private static let weekdays = ["Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed"] // 1 January 1970 was a Thursday
    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// The clock digits, and "am" or "pm" when the format is 12-hour.
    static func parts(_ time: WallTime, is24Hour: Bool) -> (digits: String, suffix: String?) {
        let minute = String(format: "%02d", time.minute)
        guard !is24Hour else { return (String(format: "%02d", time.hour) + ":" + minute, nil) }
        let hour = time.hour % 12 == 0 ? 12 : time.hour % 12
        return ("\(hour):\(minute)", time.hour < 12 ? "am" : "pm")
    }

    static func clock(_ time: WallTime, is24Hour: Bool) -> String {
        let (digits, suffix) = parts(time, is24Hour: is24Hour)
        return [digits, suffix].compactMap { $0 }.joined(separator: " ")
    }

    /// 0 is Thursday, 2 is Saturday, 3 is Sunday.
    static func weekdayIndex(_ day: Int) -> Int { ((day % 7) + 7) % 7 }

    static func weekday(_ day: Int) -> String { weekdays[weekdayIndex(day)] }

    /// Minutes after midnight as "9 am", "9:15 am" or "09:15".
    static func minuteOfDay(_ minuteOfDay: Int, is24Hour: Bool) -> String {
        let (hour, minute) = minuteOfDay.quotientAndRemainder(dividingBy: 60)
        guard !is24Hour else { return String(format: "%02d:%02d", hour, minute) }
        let digits = "\(hour % 12 == 0 ? 12 : hour % 12)" + (minute == 0 ? "" : String(format: ":%02d", minute))
        return digits + (hour % 24 < 12 ? " am" : " pm")
    }

    /// "Thu 31 Dec", or "Thu 31" when `isShort`.
    static func date(day: Int, isShort: Bool = false) -> String {
        let weekday = self.weekday(day)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let date = Date(timeIntervalSince1970: Double(day * WallTime.secondsPerDay))
        let parts = calendar.dateComponents([.month, .day], from: date)
        let short = "\(weekday) \(parts.day ?? 1)"
        return isShort ? short : "\(short) \(months[(parts.month ?? 1) - 1])"
    }

    /// "+5h 30m", "−8h", "+45m".
    static func signedDuration(seconds: Int) -> String {
        (seconds < 0 ? "−" : "+") + duration(seconds: seconds)
    }

    /// The hour difference to your own place: "+5h 30m" or "Same time".
    static func difference(seconds: Int) -> String {
        seconds == 0 ? "Same time" : signedDuration(seconds: seconds)
    }

    /// "5h 30m", without a sign.
    static func duration(seconds: Int) -> String {
        let minutes = abs(seconds) / 60
        let parts = [minutes / 60 > 0 ? "\(minutes / 60)h" : nil, minutes % 60 > 0 ? "\(minutes % 60)m" : nil]
        let text = parts.compactMap { $0 }.joined(separator: " ")
        return text.isEmpty ? "0m" : text
    }
}
