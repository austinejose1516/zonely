import Foundation

/// A named spot on the map. The position is only used for sunrise and sunset.
struct Place: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var region = ""
    var zoneID: String
    var latitude: Double
    var longitude: Double
    var isFavourite = false
    /// Set only when the user changed the usual hours.
    var ownWorkHours: WorkHours?
    /// Set only when the user changed the work days. 0 is Thursday.
    var ownDaysOff: Set<Int>?

    var zone: TimeZone { TimeZone(identifier: zoneID) ?? .gmt }

    /// The region without the state: "USA" for "California, USA".
    var country: String { region.components(separatedBy: ", ").last ?? region }
    var workHours: WorkHours { ownWorkHours ?? .usual(in: country) }
    var daysOff: Set<Int> { ownDaysOff ?? Weekend.days(in: country) }
    var hasOwnWork: Bool { ownWorkHours != nil || ownDaysOff != nil }

    func isSameSpot(as other: Place) -> Bool {
        zoneID == other.zoneID
            && abs(latitude - other.latitude) < 0.2
            && abs(longitude - other.longitude) < 0.2
    }
}

extension Place {
    static let defaultHome = Place(name: "India", region: "India", zoneID: "Asia/Kolkata", latitude: 9.93, longitude: 76.27)

    static let defaults = [
        Place(name: "Ireland", region: "Ireland", zoneID: "Europe/Dublin", latitude: 53.33, longitude: -6.25),
        Place(name: "Colombia", region: "Colombia", zoneID: "America/Bogota", latitude: 4.61, longitude: -74.08),
        Place(name: "France", region: "France", zoneID: "Europe/Paris", latitude: 48.85, longitude: 2.35),
        Place(name: "China", region: "China", zoneID: "Asia/Shanghai", latitude: 39.91, longitude: 116.40),
        Place(name: "Sri Lanka", region: "Sri Lanka", zoneID: "Asia/Colombo", latitude: 6.94, longitude: 79.85),
        Place(name: "San Jose", region: "California, USA", zoneID: "America/Los_Angeles", latitude: 37.34, longitude: -121.89),
    ]
}
