import AppKit
import Observation

/// One place with everything the panel shows about it at one moment.
struct PlaceTime: Identifiable {
    let place: Place
    let wall: WallTime
    /// Days away from the real today at home: -1 is yesterday, 1 is tomorrow.
    let dayDifference: Int
    let secondsFromHome: Int
    let sun: Sun.State

    var id: UUID { place.id }
    var dayPart: DayPart { DayPart(at: wall, in: place, isSunUp: sun.isUp) }
}

@Observable
final class AppModel {
    enum Mode: Equatable {
        case list, find
        /// Dragging the places into another order.
        case order
        /// Typing the time of the place with this ID.
        case editTime(UUID)
    }

    static let sliderStep: TimeInterval = 5 * 60
    static let sliderRange: TimeInterval = 24 * 3600
    private static let undoSeconds = 8.0

    let cities: CityIndex
    private let store: UserDefaults
    private var saved: SavedState { didSet { save() } }

    private(set) var now = Date()
    /// The moment the user plans for. Nil means now.
    private(set) var planned: Date?
    private(set) var newPlaceID: UUID?
    /// The place that shows its details.
    private(set) var openPlaceID: UUID?
    /// True while the open place also shows the editor for its work hours.
    var isEditingHours = false
    private(set) var placesBeforeChange: [Place]?
    /// Set only when the last change also changed the sort order.
    private var sortBeforeChange: SortOrder?
    private var undoTimer: Task<Void, Never>?
    var mode = Mode.list
    var isEditingTime: Bool { if case .editTime = mode { true } else { false } }

    init(store: UserDefaults = .standard, cities: CityIndex = .bundled()) {
        self.store = store
        self.cities = cities
        saved = store.data(forKey: SavedState.key)
            .flatMap { try? JSONDecoder().decode(SavedState.self, from: $0) } ?? SavedState()
        updateHome(zone: .current)
    }

    private func save() {
        do {
            store.set(try JSONEncoder().encode(saved), forKey: SavedState.key)
        } catch {
            NSLog("Could not save the settings: \(error)")
        }
    }

    // MARK: Time

    var shown: Date { planned ?? now }
    var isPlanning: Bool { planned != nil }
    var secondsFromNow: TimeInterval { planned.map { $0.timeIntervalSince(now.flooredToMinute) } ?? 0 }

    func tick(_ date: Date = Date()) {
        now = date
    }

    func plan(for date: Date?) {
        let thisMinute = now.flooredToMinute
        guard let date, date != thisMinute else { return planned = nil }
        planned = min(max(date, thisMinute - Self.sliderRange), thisMinute + Self.sliderRange)
    }

    /// Moves to the closest 5-minute stop. Close to now, it goes back to now.
    func slide(to secondsFromNow: TimeInterval) {
        guard abs(secondsFromNow) >= Self.sliderStep / 2 else { return plan(for: nil) }
        let target = now.timeIntervalSince1970 + secondsFromNow
        plan(for: Date(timeIntervalSince1970: (target / Self.sliderStep).rounded() * Self.sliderStep))
    }

    func step(forward isForward: Bool) {
        let position = shown.timeIntervalSince1970 / Self.sliderStep
        let stop = isForward ? position.rounded(.down) + 1 : position.rounded(.up) - 1
        plan(for: Date(timeIntervalSince1970: stop * Self.sliderStep))
    }

    func time(for place: Place) -> PlaceTime {
        let wall = WallTime(shown, in: place.zone)
        return PlaceTime(
            place: place,
            wall: wall,
            dayDifference: wall.day - WallTime(now, in: home.zone).day,
            secondsFromHome: wall.offset - WallTime(shown, in: home.zone).offset,
            sun: Sun.state(at: shown, latitude: place.latitude, longitude: place.longitude)
        )
    }

    func clockText(_ time: WallTime) -> String {
        TimeText.clock(time, is24Hour: is24Hour)
    }

    /// Favourite places for the menu bar. Always the real time, never the planned one.
    var menuBarTimes: [MenuBarTime] {
        let favourites = rows.filter(\.isFavourite)
        return favourites.map { place in
            let parts = TimeText.parts(WallTime(now, in: place.zone), is24Hour: is24Hour)
            return MenuBarTime(label: menuBarName(of: place, among: favourites), digits: parts.digits, suffix: parts.suffix)
        }
    }

    /// Only the flag, to save space. Two favourites in one country also need their names.
    private func menuBarName(of place: Place, among favourites: [Place]) -> String {
        guard let flag = Flag.emoji(of: place.country) else { return place.name }
        let isOnlyOne = favourites.filter { $0.country == place.country }.count == 1
        return isOnlyOne ? flag : "\(flag) \(place.name)"
    }

    // MARK: Places

    var home: Place { saved.home }

    /// Favourites first. The chosen order counts inside each group.
    var rows: [Place] {
        let sorted = sortedPlaces
        return sorted.filter(\.isFavourite) + sorted.filter { !$0.isFavourite }
    }

    private var sortedPlaces: [Place] {
        let others = saved.places.filter { !($0.name == home.name && $0.zoneID == home.zoneID) }
        switch saved.sort {
        case .mine: return others
        case .name: return others.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .time: return others.sorted { $0.zone.secondsFromGMT(for: shown) < $1.zone.secondsFromGMT(for: shown) }
        }
    }

    func existingPlace(at spot: Place) -> Place? {
        ([home] + saved.places).first { $0.isSameSpot(as: spot) }
    }

    func add(_ city: Place) {
        guard existingPlace(at: city) == nil else { return }
        let place = Place(name: city.name, region: city.region, zoneID: city.zoneID, latitude: city.latitude, longitude: city.longitude)
        changePlaces { $0.append(place) }
        newPlaceID = place.id
        mode = .list
    }

    func remove(_ place: Place) {
        changePlaces { $0.removeAll { $0.id == place.id } }
    }

    func undoLastChange() {
        guard let placesBeforeChange else { return }
        saved.places = placesBeforeChange
        if let sortBeforeChange { saved.sort = sortBeforeChange }
        forgetLastChange()
    }

    func rename(_ place: Place, to name: String) {
        let name = name.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        update(place) { $0.name = name }
    }

    func toggleFavourite(_ place: Place) {
        update(place) { $0.isFavourite.toggle() }
    }

    func setWorkHours(_ hours: WorkHours, for place: Place) {
        update(place) { $0.ownWorkHours = hours }
    }

    /// Turns one work day on or off. One work day always stays.
    func toggleWorkDay(_ day: Int, for place: Place) {
        let daysOff = place.daysOff.symmetricDifference([day])
        guard daysOff.count < 7 else { return }
        update(place) { $0.ownDaysOff = daysOff }
    }

    func resetWork(for place: Place) {
        update(place) {
            $0.ownWorkHours = nil
            $0.ownDaysOff = nil
        }
    }

    func toggleDetails(of place: Place) {
        openPlaceID = openPlaceID == place.id ? nil : place.id
        isEditingHours = false
    }

    private func update(_ place: Place, change: (inout Place) -> Void) {
        if place.id == home.id { return change(&saved.home) }
        guard let index = saved.places.firstIndex(where: { $0.id == place.id }) else { return }
        change(&saved.places[index])
    }

    private func changePlaces(_ change: (inout [Place]) -> Void) {
        forgetLastChange()
        placesBeforeChange = saved.places
        change(&saved.places)
        undoTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.undoSeconds))
            guard !Task.isCancelled else { return }
            self?.forgetLastChange()
        }
    }

    private func forgetLastChange() {
        undoTimer?.cancel()
        placesBeforeChange = nil
        sortBeforeChange = nil
        newPlaceID = nil
    }

    func startOrdering() {
        openPlaceID = nil
        isEditingHours = false
        mode = .order
    }

    /// Moves a place inside its group: favourites, or the others. The order on the screen becomes "My order".
    func move(_ place: Place, to index: Int) {
        var group = rows.filter { $0.isFavourite == place.isFavourite }
        guard let start = group.firstIndex(where: { $0.id == place.id }), index != start, group.indices.contains(index) else { return }
        group.insert(group.remove(at: start), at: index)
        let shownOrder = Self.refill(sortedPlaces, with: group)
        let oldSort = saved.sort
        changePlaces { $0 = Self.refill($0, with: shownOrder) }
        sortBeforeChange = oldSort
        saved.sort = .mine
    }

    /// Puts `ordered` into the spots that the same places have in `all`. Other places keep their spot.
    private static func refill(_ all: [Place], with ordered: [Place]) -> [Place] {
        let ids = Set(ordered.map(\.id))
        var next = ordered.makeIterator()
        return all.map { ids.contains($0.id) ? next.next() ?? $0 : $0 }
    }

    /// When the Mac moves to another time zone, that zone becomes home and the old home stays in the list.
    func updateHome(zone: TimeZone) {
        guard zone.identifier != home.zoneID, let city = cities.biggestCity(in: zone.identifier) else { return }
        let oldHome = home
        let known = saved.places.first { $0.zoneID == zone.identifier }
        let isWholeCountry = cities.hasOneZone(country: city.region)
        saved.home = known ?? Place(
            name: isWholeCountry ? city.region : city.name, region: city.region,
            zoneID: city.zoneID, latitude: city.latitude, longitude: city.longitude
        )
        if !saved.places.contains(where: { $0.id == oldHome.id }) { saved.places.insert(oldHome, at: 0) }
    }

    // MARK: Settings

    var is24Hour: Bool {
        get { saved.is24Hour }
        set { saved.is24Hour = newValue }
    }

    var theme: Theme {
        get { saved.theme }
        set { saved.theme = newValue }
    }

    var backdrop: Backdrop {
        get { saved.backdrop ?? .frosted }
        set { saved.backdrop = newValue }
    }

    var sort: SortOrder {
        get { saved.sort }
        set { saved.sort = newValue }
    }

    var shortcut: Shortcut {
        get { saved.shortcut }
        set { saved.shortcut = newValue }
    }

    func panelDidClose() {
        mode = .list
        planned = nil
        openPlaceID = nil
        isEditingHours = false
    }
}
