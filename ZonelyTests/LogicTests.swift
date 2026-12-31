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

    @Test func movedPlacesStayAndUndoBringsThemBack() {
        let store = UserDefaults(suiteName: "test-\(UUID())")!
        let model = makeModel(store)
        model.move(model.rows[4], to: 1)
        #expect(model.rows.map(\.name) == ["Ireland", "Sri Lanka", "Colombia", "France", "China", "San Jose"])
        #expect(makeModel(store).rows.map(\.name) == model.rows.map(\.name))
        model.undoLastChange()
        #expect(model.rows.map(\.name) == ["Ireland", "Colombia", "France", "China", "Sri Lanka", "San Jose"])
        model.move(model.rows[0], to: -1)
        model.move(model.rows[5], to: 6)
        #expect(model.placesBeforeChange == nil)
    }

    @Test func aMoveKeepsTheSortedOrderOnTheScreen() {
        let model = makeModel()
        model.sort = .name
        #expect(model.rows.map(\.name) == ["China", "Colombia", "France", "Ireland", "San Jose", "Sri Lanka"])
        model.move(model.rows[5], to: 0)
        #expect(model.sort == .mine)
        #expect(model.rows.map(\.name) == ["Sri Lanka", "China", "Colombia", "France", "Ireland", "San Jose"])
        model.undoLastChange()
        #expect(model.sort == .name)
        model.sort = .mine
        #expect(model.rows.map(\.name) == ["Ireland", "Colombia", "France", "China", "Sri Lanka", "San Jose"])
    }

    @Test func favouritesMoveOnlyAmongFavourites() {
        let model = makeModel()
        model.toggleFavourite(model.rows[2])
        model.toggleFavourite(model.rows[4])
        #expect(model.rows.map(\.name) == ["France", "Sri Lanka", "Ireland", "Colombia", "China", "San Jose"])
        model.move(model.rows[0], to: 1)
        model.move(model.rows[0], to: 2)
        model.move(model.rows[2], to: 3)
        #expect(model.rows.map(\.name) == ["Sri Lanka", "France", "Colombia", "China", "San Jose", "Ireland"])
    }

    /// After a trip, the old spot of the home place stays, also when the others move.
    @Test func aHiddenPlaceKeepsItsSpot() {
        let model = makeModel()
        model.updateHome(zone: TimeZone(identifier: "Europe/Paris")!)
        #expect(model.home.name == "France")
        model.move(model.rows[0], to: 1)
        #expect(model.rows.map(\.name) == ["Ireland", "India", "Colombia", "China", "Sri Lanka", "San Jose"])
        model.updateHome(zone: india)
        #expect(model.rows.map(\.name) == ["Ireland", "Colombia", "France", "China", "Sri Lanka", "San Jose"])
    }

    @Test func everyCountryHasAFlag() throws {
        let url = try #require(Bundle.main.url(forResource: "cities", withExtension: "tsv"))
        let regions = Set(try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map { String($0.split(separator: "\t")[1]) })
        #expect(Set(regions.map { makePlace($0).country }.filter { Flag.emoji(of: $0) == nil }).isEmpty)
        #expect(regions.count > 200)
        #expect(["Ireland", "USA", "UAE", "Turkey"].map { Flag.emoji(of: $0) } == ["🇮🇪", "🇺🇸", "🇦🇪", "🇹🇷"])
        #expect(Flag.emoji(of: "") == nil)
    }

    /// "Order added" has another label now. The saved word must stay the same.
    @Test func oldSortOrderStillLoads() {
        #expect(Zonely.SortOrder(rawValue: "Order added") == .mine)
        #expect(Zonely.SortOrder.mine.label == "My order")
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
        #expect(second.menuBarTimes == [MenuBarTime(label: "🇮🇪", digits: "04:09", suffix: nil)])
        #expect(MenuBarTitle.text(for: second.menuBarTimes).string == "🇮🇪 04:09")
    }

    @Test func menuBarShowsNamesOnlyWhenFlagsRepeat() {
        let model = makeModel()
        model.toggleFavourite(model.rows[0])
        model.add(model.cities.search("new york city")[0])
        model.rows.filter { $0.country == "USA" }.forEach(model.toggleFavourite)
        #expect(model.menuBarTimes.map(\.label) == ["🇮🇪", "🇺🇸 San Jose", "🇺🇸 New York City"])
        #expect(MenuBarTitle.text(for: model.menuBarTimes).string == "🇮🇪 4:09am|🇺🇸 San Jose 8:09pm|🇺🇸 New York City 11:09pm")
        #expect(MenuBarTitle.text(for: []).length == 0)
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

    private func makePlace(_ region: String, zoneID: String = "GMT") -> Place {
        Place(name: "Test", region: region, zoneID: zoneID, latitude: 51.5, longitude: 0)
    }

    private func date(_ text: String) throws -> Date {
        try #require(ISO8601DateFormatter().date(from: text))
    }

    @Test(arguments: [
        ("2026-12-31T09:00:00Z", DayPart.work), ("2026-12-31T16:59:00Z", .work), ("2026-12-31T17:00:00Z", .late),
        ("2026-12-31T06:00:00Z", .early), ("2026-12-31T05:59:00Z", .night), ("2026-12-31T22:00:00Z", .night),
        ("2027-01-01T12:00:00Z", .work), ("2027-01-02T12:00:00Z", .weekend), ("2027-01-03T23:00:00Z", .night),
    ])
    func partOfTheDay(moment: String, expected: DayPart) throws {
        let wall = WallTime(try date(moment), in: .gmt)
        #expect(DayPart(at: wall, in: makePlace("Ireland")) == expected)
    }

    /// Slow taps every 5 minutes, medium every 15, fast every 30. It taps on arrival, in both directions.
    @Test(arguments: [
        (10, "10:00", "10:05", true), (10, "10:05", "10:00", true), (10, "10:01", "10:04", false),
        (50, "10:00", "10:10", false), (50, "10:10", "10:15", true), (50, "10:20", "10:15", true), (50, "10:15", "10:10", false),
        (200, "10:10", "10:20", false), (200, "10:20", "10:40", true), (200, "10:40", "10:20", true), (200, "10:30", "10:30", false),
    ] as [(CGFloat, String, String, Bool)])
    func tapsDependOnTheSpeed(speed: CGFloat, from: String, to: String, expected: Bool) throws {
        let step = TapStep(speed: speed)
        #expect(step.isReached(from: try date("2026-12-31T\(from):00Z"), to: try date("2026-12-31T\(to):00Z")) == expected)
    }

    /// From 5 am, the night ends when the sun is up. It ends at 6 am in any case.
    @Test(arguments: [
        ("2026-12-31T05:59:00Z", DayPart.night), ("2026-12-31T06:00:00Z", .early), // still dark in winter
        ("2026-06-22T04:59:00Z", .night), ("2026-06-22T05:00:00Z", .early), // the sun is up since 3:43
        ("2026-06-21T05:30:00Z", .weekend), ("2026-06-22T22:00:00Z", .night),
    ])
    func nightEndsWithTheSun(moment: String, expected: DayPart) throws {
        let model = makeModel()
        model.tick(try date(moment))
        #expect(model.time(for: makePlace("Ireland")).dayPart == expected)
    }

    @Test func morningInColombiaIsEarly() throws {
        let model = makeModel()
        let colombia = try #require(model.rows.first { $0.name == "Colombia" })
        model.tick(try date("2026-12-31T11:59:00Z")) // 6:59 am there
        #expect(model.time(for: colombia).sun.isUp)
        #expect(model.time(for: colombia).dayPart == .early)
        model.tick(try date("2026-12-31T10:30:00Z"))
        #expect(model.time(for: colombia).dayPart == .night)
    }

    @Test func eachCountryHasItsOwnWeekend() throws {
        let friday = WallTime(try date("2027-01-01T12:00:00Z"), in: .gmt)
        let sunday = WallTime(try date("2027-01-03T12:00:00Z"), in: .gmt)
        #expect(DayPart(at: friday, in: makePlace("Saudi Arabia")) == .weekend)
        #expect(DayPart(at: sunday, in: makePlace("Saudi Arabia")) == .work)
        #expect(makePlace("Saudi Arabia").workDaysText == "Sun–Thu")
        #expect(makePlace("Iran").workDaysText == "Sat–Thu")
        for region in ["India", "UAE", "California, USA", ""] { #expect(makePlace(region).workDaysText == "Mon–Fri") }
    }

    @Test func workStatusCountsToTheNextChange() throws {
        let ireland = makePlace("Ireland")
        #expect(ireland.workStatusText(at: try date("2026-12-31T14:25:00Z")) == "2h 35m left")
        #expect(ireland.workStatusText(at: try date("2026-12-31T07:25:00Z")) == "in 1h 35m")
        #expect(ireland.workStatusText(at: try date("2027-01-01T18:00:00Z")) == "starts Mon")
    }

    @Test func clockChanges() throws {
        let winter = try #require(makePlace("Ireland", zoneID: "Europe/Dublin").nextClockChange(after: morning))
        #expect(winter.date == (try date("2027-03-28T01:00:00Z")) && winter.shift == 3600)
        let summer = try #require(makePlace("Ireland", zoneID: "Europe/Dublin").nextClockChange(after: winter.date + 60))
        #expect(summer.shift == -3600)
        #expect(makePlace("India", zoneID: "Asia/Kolkata").nextClockChange(after: morning) == nil)
    }

    @Test func daylightIsOnTheSameDay() throws {
        let sanJose = Place.defaults[5]
        let day = WallTime(morning, in: california).day
        let noon = WallTime.date(day: day, hour: 12, minute: 0, in: california)
        let sun = try #require(Sun.daylight(near: noon, latitude: sanJose.latitude, longitude: sanJose.longitude))
        #expect(WallTime(sun.start, in: california).day == day && WallTime(sun.end, in: california).day == day)
        #expect((9.0...10.0).contains(sun.duration / 3600))
    }

    @Test func minutesOfTheDay() {
        #expect([0, 555, 720, 1065, 1440].map { TimeText.minuteOfDay($0, is24Hour: false) } == ["12 am", "9:15 am", "12 pm", "5:45 pm", "12 am"])
        #expect(TimeText.minuteOfDay(555, is24Hour: true) == "09:15")
    }

    @Test func workHoursMoveInQuarterHours() throws {
        let hours = WorkHours()
        #expect(hours.moving(.start, to: 561).start == 555)
        #expect(hours.moving(.start, to: 2000).start == hours.end - 15)
        #expect(hours.moving(.end, to: 0).end == hours.start + 15)
        #expect(hours.moving(.end, to: 9999).end == 1440)
        var place = makePlace("Ireland")
        place.ownWorkHours = WorkHours(start: 555, end: 1065)
        #expect(DayPart(at: WallTime(try date("2026-12-31T09:14:00Z"), in: .gmt), in: place) == .early)
        #expect(DayPart(at: WallTime(try date("2026-12-31T09:15:00Z"), in: .gmt), in: place) == .work)
        #expect(DayPart(at: WallTime(try date("2026-12-31T17:45:00Z"), in: .gmt), in: place) == .late)
        #expect(place.workStatusText(at: try date("2026-12-31T17:00:00Z")) == "45m left")
        place.ownWorkHours = WorkHours(start: 1200, end: 1440)
        #expect(place.workStatusText(at: try date("2026-12-31T23:30:00Z")) == "30m left")
    }

    @Test func workDaysCanChange() throws {
        let model = makeModel()
        var ireland: Place { model.rows[0] }
        let friday = 1, sunday = 3, wednesday = 6
        model.toggleWorkDay(friday, for: ireland)
        model.toggleWorkDay(sunday, for: ireland)
        #expect(ireland.workDaysText == "Sun–Thu")
        #expect(DayPart(at: WallTime(try date("2027-01-03T12:00:00Z"), in: .gmt), in: ireland) == .work)
        model.toggleWorkDay(wednesday, for: ireland)
        #expect(ireland.workDaysText == "4 days")
        for day in 0..<7 where !ireland.daysOff.contains(day) { model.toggleWorkDay(day, for: ireland) }
        #expect(ireland.daysOff.count == 6)
        #expect(ireland.workDaysText.count == 3)
        model.resetWork(for: ireland)
        #expect(ireland.workDaysText == "Mon–Fri" && !ireland.hasOwnWork)
    }

    @Test func favouritesComeFirst() {
        let model = makeModel()
        model.toggleFavourite(model.rows[3])
        #expect(model.rows.map(\.name) == ["China", "Ireland", "Colombia", "France", "Sri Lanka", "San Jose"])
        model.toggleFavourite(model.rows[0])
        #expect(model.rows[0].name == "Ireland")
    }

    @Test func ownWorkHoursAreSaved() {
        let store = UserDefaults(suiteName: "test-\(UUID())")!
        let first = makeModel(store)
        #expect(first.rows[1].workHours == WorkHours(start: 480, end: 1020))
        first.setWorkHours(WorkHours(start: 615, end: 1140), for: first.rows[1])
        #expect(makeModel(store).rows[1].workHours == WorkHours(start: 615, end: 1140))
        first.resetWork(for: first.rows[1])
        #expect(makeModel(store).rows[1].workHours == WorkHours(start: 480, end: 1020))
    }

    @Test func fullHoursFromATestBuildStay() throws {
        let old = try JSONDecoder().decode(WorkHours.self, from: Data(#"{"start":10,"end":19}"#.utf8))
        #expect(old == WorkHours(start: 600, end: 1140))
        #expect(try JSONDecoder().decode(WorkHours.self, from: JSONEncoder().encode(old)) == old)
    }

    /// Version 0.2.0 saved places without work hours. An update must not lose them.
    @Test func placesFromTheOldVersionStay() throws {
        let store = UserDefaults(suiteName: "test-\(UUID())")!
        let place = #"{"id":"6B29FC40-CA47-1067-B31D-00DD010662DA","name":"%@","region":"India","zoneID":"Asia/Kolkata","latitude":9.9,"longitude":76.2,"isFavourite":true}"#
        let home = place.replacingOccurrences(of: "%@", with: "Home"), old = place.replacingOccurrences(of: "%@", with: "Old").replacingOccurrences(of: "02DA", with: "02DB")
        let json = #"{"home":\#(home),"places":[\#(old)],"is24Hour":true,"theme":"Dark","sort":"Name","shortcut":"\#(Shortcut.none.rawValue)"}"#
        store.set(Data(json.utf8), forKey: SavedState.key)
        let model = makeModel(store)
        #expect(model.rows.map(\.name) == ["Old"])
        #expect(model.is24Hour)
        #expect(model.backdrop == .frosted)
        model.backdrop = .dusk
        #expect(makeModel(store).backdrop == .dusk)
    }

    /// Small text (`quiet`: 72% of the text colour, which is 85% black or white) needs a contrast of 4.5 on every gradient.
    @Test(arguments: [false, true]) func gradientsAreEasyToRead(isDark: Bool) {
        func light(_ parts: [Double]) -> Double {
            let linear = parts.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        for color in Backdrop.gradients.flatMap({ $0.gradient(isDark: isDark) }) {
            let back = [16, 8, 0].map { Double(color >> $0 & 0xFF) / 255 }
            let strength = 0.72 * 0.85, ink = isDark ? 1.0 : 0.0
            let text = back.map { $0 * (1 - strength) + ink * strength }
            let both = [light(back), light(text)].sorted()
            #expect((both[1] + 0.05) / (both[0] + 0.05) >= 4.5)
        }
        #expect(Backdrop.gradients.allSatisfy { $0.gradient(isDark: isDark).count == 2 })
    }
}
