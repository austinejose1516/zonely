import Foundation
import Testing
@testable import Zonely

@MainActor
struct LogicTests {
    private let india = TimeZone(identifier: "Asia/Kolkata")!
    private let california = TimeZone(identifier: "America/Los_Angeles")!
    /// Thu 31 Dec 2026, 9:39 am in India.
    private let morning = ISO8601DateFormatter().date(from: "2026-12-31T09:39:00+05:30")!

    private func makeModel(_ store: UserDefaults? = nil) -> AppModel {
        let model = AppModel(store: store ?? UserDefaults(suiteName: "test-\(UUID())")!, cities: .bundled())
        model.updateHome(zone: india)
        model.tick(morning)
        return model
    }

    private func typed(_ text: String, is24Hour: Bool = false) -> String? {
        TypedTime.next(text, after: morning, in: india, is24Hour: is24Hour).map {
            let wall = WallTime($0, in: india)
            return TimeText.date(day: wall.day) + " " + TimeText.clock(wall, is24Hour: true)
        }
    }

    @Test func wallTimeKeepsTheDayOfEachPlace() {
        let here = WallTime(morning, in: india), there = WallTime(morning, in: california)
        #expect(TimeText.date(day: here.day) == "Thu 31 Dec")
        #expect(TimeText.clock(here, is24Hour: false) == "9:39 am")
        #expect(TimeText.date(day: there.day) == "Wed 30 Dec")
        #expect(TimeText.clock(there, is24Hour: false) == "8:09 pm")
        #expect(TimeText.clock(there, is24Hour: true) == "20:09")
    }

    @Test func midnightAndNoonReadAsTwelve() {
        let day = WallTime(morning, in: india).day
        let midnight = WallTime.date(day: day, hour: 0, minute: 5, in: india)
        let noon = WallTime.date(day: day, hour: 12, minute: 0, in: india)
        #expect(TimeText.clock(WallTime(midnight, in: india), is24Hour: false) == "12:05 am")
        #expect(TimeText.clock(WallTime(noon, in: india), is24Hour: false) == "12:00 pm")
    }

    @Test func durations() {
        #expect(TimeText.signedDuration(seconds: -19_800) == "−5h 30m")
        #expect(TimeText.signedDuration(seconds: 28_800) == "+8h")
        #expect(TimeText.signedDuration(seconds: 2_700) == "+45m")
    }

    @Test func typedTimeIsTheNextOne() {
        #expect(typed("3") == "Thu 31 Dec 15:00")
        #expect(typed("3:07 pm") == "Thu 31 Dec 15:07")
        #expect(typed("307PM") == "Thu 31 Dec 15:07")
        #expect(typed("15:07") == "Thu 31 Dec 15:07")
        #expect(typed("8 am") == "Fri 1 Jan 08:00")
        #expect(typed("12am") == "Fri 1 Jan 00:00")
        #expect(typed("12:30 pm") == "Thu 31 Dec 12:30")
        #expect(typed("9:39 am") == "Thu 31 Dec 09:39")
        #expect(typed("8", is24Hour: true) == "Fri 1 Jan 08:00")
    }

    @Test(arguments: ["", "abc", "25:00", "3:70", "13 pm", "0 am"])
    func badTimesAreRejected(text: String) {
        #expect(typed(text) == nil)
    }

    @Test func typedTimeSurvivesSummerTimeChange() {
        // In California, clocks jump from 2:00 to 3:00 on 14 March 2027.
        let before = ISO8601DateFormatter().date(from: "2027-03-13T20:00:00-08:00")!
        let result = TypedTime.next("9 am", after: before, in: california, is24Hour: false)!
        #expect(TimeText.clock(WallTime(result, in: california), is24Hour: false) == "9:00 am")
        #expect(result.timeIntervalSince(before) == 12 * 3600)
    }

    struct SunCase: Sendable {
        let zoneID: String, latitude: Double, longitude: Double, clock: String, isSunrise: Bool
    }

    /// The times that Clocker shows for the same day.
    nonisolated static let sunCases: [SunCase] = [
        SunCase(zoneID: "Europe/Dublin", latitude: 53.33, longitude: -6.25, clock: "08:40", isSunrise: true),
        SunCase(zoneID: "Europe/Paris", latitude: 48.85, longitude: 2.35, clock: "08:44", isSunrise: true),
        SunCase(zoneID: "America/Bogota", latitude: 4.61, longitude: -74.08, clock: "06:03", isSunrise: true),
        SunCase(zoneID: "Asia/Shanghai", latitude: 39.91, longitude: 116.40, clock: "16:58", isSunrise: false),
    ]

    @Test(arguments: sunCases)
    func sunMatchesClocker(sunCase: SunCase) throws {
        let next = try #require(Sun.state(at: morning, latitude: sunCase.latitude, longitude: sunCase.longitude).next)
        let zone = try #require(TimeZone(identifier: sunCase.zoneID))
        let nearby = [-2, -1, 0, 1, 2].map { TimeText.clock(WallTime(next.date + $0 * 60.0, in: zone), is24Hour: true) }
        #expect(nearby.contains(sunCase.clock))
        #expect(next.isSunrise == sunCase.isSunrise)
    }

    @Test func farNorthHasNoSunrise() {
        let tromso = Sun.state(at: morning, latitude: 69.65, longitude: 18.96)
        #expect(tromso == Sun.State(isUp: false, next: nil))
        let june = ISO8601DateFormatter().date(from: "2026-06-21T00:00:00Z")!
        #expect(Sun.state(at: june, latitude: 69.65, longitude: 18.96) == Sun.State(isUp: true, next: nil))
    }

    @Test func searchFindsCitiesAndCountries() {
        let cities = CityIndex.bundled()
        #expect(cities.search("dubai").first?.region == "UAE")
        #expect(cities.search("  BOGOTA ").first?.name == "Bogotá")
        #expect(cities.search("australia").map(\.region) == Array(repeating: "Australia", count: 6))
        #expect(Set(cities.search("san jose").map(\.region)).isSuperset(of: ["California, USA", "Costa Rica"]))
        #expect(cities.search("zzzz").isEmpty)
        #expect(cities.search("").count == 6)
        #expect(cities.search("a").count == 6)
    }

    @Test func sliderStopsEveryFiveMinutes() {
        let model = makeModel()
        model.slide(to: 100 * 60)
        #expect(model.clockText(WallTime(model.shown, in: india)) == "11:20 am")
        model.step(forward: true)
        #expect(model.clockText(WallTime(model.shown, in: india)) == "11:25 am")
        model.slide(to: 60)
        #expect(!model.isPlanning)
        model.step(forward: false)
        #expect(model.clockText(WallTime(model.shown, in: india)) == "9:35 am")
        model.slide(to: 90 * 3600)
        #expect(model.secondsFromNow == AppModel.sliderRange)
    }

    @Test func daysAreCountedFromTheRealToday() {
        let model = makeModel()
        let sanJose = Place.defaults[5]
        #expect(model.time(for: sanJose).dayDifference == -1)
        model.plan(for: morning + 15 * 3600) // 12:39 am tomorrow in India
        #expect(model.time(for: model.home).dayDifference == 1)
        #expect(model.time(for: sanJose).dayDifference == 0)
    }

    @Test func addUndoAndRemove() {
        let model = makeModel()
        let dubai = model.cities.search("dubai")[0], dublin = model.cities.search("dublin")[0]
        model.add(dubai)
        #expect(model.rows.last?.name == "Dubai")
        model.undoLastChange()
        #expect(model.rows.count == 6)
        #expect(model.existingPlace(at: dublin)?.name == "Ireland")
        model.add(dublin)
        #expect(model.rows.count == 6)
        model.remove(model.rows[0])
        #expect(!model.rows.contains { $0.name == "Ireland" })
        model.undoLastChange()
        #expect(model.rows[0].name == "Ireland")
    }

    @Test func changesAreSaved() {
        let store = UserDefaults(suiteName: "test-\(UUID())")!
        let first = makeModel(store)
        first.rename(first.rows[0], to: "  Dublin office ")
        first.rename(first.rows[1], to: "   ")
        first.toggleFavourite(first.rows[0])
        first.is24Hour = true
        let second = makeModel(store)
        #expect(second.rows[0].name == "Dublin office")
        #expect(second.rows[1].name == "Colombia")
        #expect(second.menuBarText == "Dublin office 04:09")
    }

    @Test func travelMovesHomeAndKeepsTheOldOne() {
        let model = makeModel()
        model.updateHome(zone: TimeZone(identifier: "Europe/Dublin")!)
        #expect(model.home.name == "Ireland")
        #expect(model.rows.map(\.name) == ["India", "Colombia", "France", "China", "Sri Lanka", "San Jose"])
        model.updateHome(zone: india)
        #expect(model.home.name == "India")
        #expect(model.rows.map(\.name) == ["Ireland", "Colombia", "France", "China", "Sri Lanka", "San Jose"])
    }
}
