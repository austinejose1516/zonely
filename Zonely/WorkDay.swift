import Foundation

/// The start and end of the work day, in minutes after midnight. The end can be 24:00.
struct WorkHours: Hashable {
    enum Edge { case start, end }

    static let step = 15
    static let dayMinutes = 24 * 60

    var start = 9 * 60
    var end = 17 * 60

    /// Only a guess of what is usual in an office there. The user can change it for each place.
    private static let usualByCountry = [
        "Colombia": WorkHours(start: 8 * 60, end: 17 * 60),
        "India": WorkHours(start: 9 * 60, end: 18 * 60),
        "China": WorkHours(start: 9 * 60, end: 18 * 60),
        "Japan": WorkHours(start: 9 * 60, end: 18 * 60),
        "France": WorkHours(start: 9 * 60, end: 18 * 60),
        "Spain": WorkHours(start: 9 * 60, end: 18 * 60),
    ]

    static func usual(in country: String) -> WorkHours { usualByCountry[country] ?? WorkHours() }

    subscript(edge: Edge) -> Int { edge == .start ? start : end }

    /// Moves one end to the closest 15-minute stop. The work day keeps at least one step.
    func moving(_ edge: Edge, to minute: Int) -> WorkHours {
        let stop = Int((Double(minute) / Double(Self.step)).rounded()) * Self.step
        var hours = self
        switch edge {
        case .start: hours.start = min(max(stop, 0), end - Self.step)
        case .end: hours.end = min(max(stop, start + Self.step), Self.dayMinutes)
        }
        return hours
    }
}

extension WorkHours: Codable {
    private enum CodingKeys: String, CodingKey {
        case start = "startMinute", end = "endMinute"
        /// Full hours, from a test build. Without them, one old place would reset all settings.
        case startHour = "start", endHour = "end"
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        if let hour = try values.decodeIfPresent(Int.self, forKey: .startHour) {
            start = hour * 60
            end = try values.decode(Int.self, forKey: .endHour) * 60
        } else {
            start = try values.decode(Int.self, forKey: .start)
            end = try values.decode(Int.self, forKey: .end)
        }
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(start, forKey: .start)
        try values.encode(end, forKey: .end)
    }
}

/// What people in one place usually do at one moment.
enum DayPart: String {
    case work = "Work"
    case weekend = "Weekend"
    case early = "Early"
    case late = "Late"
    case night = "Night"

    private static let awake = 7..<22
    /// In these hours the day has started only if the sun is up. Before them it is night, also in a bright summer.
    private static let sunrise = 5..<7

    init(at time: WallTime, in place: Place, isSunUp: Bool = false) {
        let hours = place.workHours
        let isDayOff = place.daysOff.contains(time.weekday)
        let minute = time.hour * 60 + time.minute
        let isAwake = Self.awake.contains(time.hour) || (isSunUp && Self.sunrise.contains(time.hour))
        if !isDayOff, minute >= hours.start, minute < hours.end {
            self = .work
        } else if !isAwake {
            self = .night
        } else if isDayOff {
            self = .weekend
        } else {
            self = minute < hours.start ? .early : .late
        }
    }
}

/// The days off in each country, from macOS. Friday and Saturday in Egypt, for example.
enum Weekend {
    private static let usual: Set = [2, 3] // Saturday and Sunday
    /// macOS lists only Sunday for India, but most offices close on both days.
    private static let corrections = ["India": usual]

    private static let byCountry: [String: Set<Int>] = {
        let english = Locale(identifier: "en")
        let countries = Locale.Region.isoRegions.compactMap { region -> (String, Set<Int>)? in
            guard let name = english.localizedString(forRegionCode: region.identifier) else { return nil }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .gmt
            calendar.locale = Locale(identifier: "en_\(region.identifier)")
            let daysOff = (0..<7).filter {
                calendar.isDateInWeekend(Date(timeIntervalSince1970: Double($0 * WallTime.secondsPerDay)))
            }
            return (name, Set(daysOff))
        }
        return Dictionary(countries) { first, _ in first }.merging(corrections) { _, correction in correction }
    }()

    static func days(in country: String) -> Set<Int> { byCountry[country] ?? usual }
}

/// The words in the open part of a row.
extension Place {
    /// "Mon–Fri", "Sun–Thu", "Mon Wed Fri", or "4 days" when the names do not fit.
    var workDaysText: String {
        let workDays = [4, 5, 6, 0, 1, 2, 3].filter { !daysOff.contains($0) } // from Monday
        if workDays.count == 7 { return "every day" }
        let firsts = workDays.filter { daysOff.contains(($0 + 6) % 7) }
        let lasts = workDays.filter { daysOff.contains(($0 + 1) % 7) }
        if workDays.count > 1, firsts.count == 1 { return TimeText.weekday(firsts[0]) + "–" + TimeText.weekday(lasts[0]) }
        guard workDays.count <= 3 else { return "\(workDays.count) days" }
        return workDays.map(TimeText.weekday).joined(separator: " ")
    }

    /// "2h 35m left", "in 1h 35m" or "starts Mon".
    func workStatusText(at date: Date) -> String {
        let wall = WallTime(date, in: zone)
        if DayPart(at: wall, in: self) == .work {
            let end = WallTime.date(day: wall.day, hour: 0, minute: workHours.end, in: zone)
            return TimeText.duration(seconds: Int(end.timeIntervalSince(date.flooredToMinute))) + " left"
        }
        let starts = (wall.day...wall.day + 7)
            .filter { !daysOff.contains(TimeText.weekdayIndex($0)) }
            .map { (day: $0, date: WallTime.date(day: $0, hour: 0, minute: workHours.start, in: zone)) }
        guard let next = starts.first(where: { $0.date > date }) else { return "" }
        let wait = Int(next.date.timeIntervalSince(date.flooredToMinute))
        return wait < WallTime.secondsPerDay
            ? "in " + TimeText.duration(seconds: wait)
            : "starts " + TimeText.weekday(next.day)
    }

    /// The next summer or winter time change. Nil when the clocks there do not change.
    func nextClockChange(after date: Date) -> (date: Date, shift: Int)? {
        guard let change = zone.nextDaylightSavingTimeTransition(after: date) else { return nil }
        return (change, zone.secondsFromGMT(for: change) - zone.secondsFromGMT(for: change - 1))
    }
}
