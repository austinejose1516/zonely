import Foundation

/// Sunrise and sunset from the standard sun position formula. Good to about one minute.
enum Sun {
    struct Event: Equatable {
        let date: Date
        let isSunrise: Bool
    }

    struct State: Equatable {
        let isUp: Bool
        /// Nil near the poles, when the sun does not rise or set for days.
        let next: Event?
    }

    static func state(at date: Date, latitude: Double, longitude: Double) -> State {
        let days = (-1...2).map { solarDay(near: date, dayShift: $0, latitude: latitude, longitude: longitude) }
        let events = days.flatMap { day -> [Event] in
            guard case .normal(let sunrise, let sunset) = day else { return [] }
            return [Event(date: sunrise, isSunrise: true), Event(date: sunset, isSunrise: false)]
        }
        if let next = events.first(where: { $0.date > date }) {
            return State(isUp: !next.isSunrise, next: next)
        }
        return State(isUp: days[1] == .alwaysUp, next: nil)
    }

    /// Sunrise to sunset on the day with this noon. Nil when the sun does not rise or set.
    static func daylight(near noon: Date, latitude: Double, longitude: Double) -> DateInterval? {
        guard case .normal(let sunrise, let sunset) = solarDay(near: noon, dayShift: 0, latitude: latitude, longitude: longitude) else { return nil }
        return DateInterval(start: sunrise, end: sunset)
    }

    private enum SolarDay: Equatable {
        case normal(sunrise: Date, sunset: Date)
        case alwaysUp
        case alwaysDown
    }

    private static func solarDay(near date: Date, dayShift: Int, latitude: Double, longitude: Double) -> SolarDay {
        let unixTimeOfJ2000 = 946_728_000.0 // 1 January 2000, 12:00 GMT
        let radians = Double.pi / 180
        let westTurns = -longitude / 360
        let daysSinceJ2000 = (date.timeIntervalSince1970 - unixTimeOfJ2000) / 86_400 + Double(dayShift)
        let transit = (daysSinceJ2000 - 0.0009 - westTurns).rounded() + 0.0009 + westTurns

        let anomaly = radians * (357.5291 + 0.98560028 * transit)
        let center = radians * (1.9148 * sin(anomaly) + 0.02 * sin(2 * anomaly) + 0.0003 * sin(3 * anomaly))
        let eclipticLongitude = anomaly + center + radians * 102.9372 + .pi
        let declination = asin(sin(eclipticLongitude) * sin(radians * 23.4397))
        let noon = transit + 0.0053 * sin(anomaly) - 0.0069 * sin(2 * eclipticLongitude)

        let horizon = sin(radians * -0.833) // the sun's edge, with the bend of light in the air
        let cosine = (horizon - sin(radians * latitude) * sin(declination)) / (cos(radians * latitude) * cos(declination))
        if cosine < -1 { return .alwaysUp }
        if cosine > 1 { return .alwaysDown }
        let halfDay = acos(cosine) / (2 * .pi)
        let toDate = { (day: Double) in Date(timeIntervalSince1970: unixTimeOfJ2000 + day * 86_400) }
        return .normal(sunrise: toDate(noon - halfDay), sunset: toDate(noon + halfDay))
    }
}
