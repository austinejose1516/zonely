import Foundation

/// The city list inside the app (GeoNames, CC BY 4.0), biggest cities first.
struct CityIndex: Sendable {
    static let maxResults = 6
    private static let commonNames = ["Dubai", "London", "New York City", "Tokyo", "Singapore", "Sydney"]

    private struct Entry: Sendable {
        let place: Place
        let name: String
        let region: String
    }

    private let entries: [Entry]
    let common: [Place]

    init(tsv: String) {
        let places = tsv.split(separator: "\n").compactMap { line -> Place? in
            let columns = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard columns.count == 5, let latitude = Double(columns[3]), let longitude = Double(columns[4]) else { return nil }
            return Place(name: columns[0], region: columns[1], zoneID: columns[2], latitude: latitude, longitude: longitude)
        }
        entries = places.map { Entry(place: $0, name: Self.plain($0.name), region: Self.plain($0.region)) }
        common = Self.commonNames.compactMap { name in places.first { $0.name == name } }
    }

    static func bundled() -> CityIndex {
        guard let url = Bundle.main.url(forResource: "cities", withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { preconditionFailure("cities.tsv is missing from the app") }
        return CityIndex(tsv: text)
    }

    /// Best matches first: city name, then country, then any other word.
    func search(_ text: String) -> [Place] {
        let query = Self.plain(text)
        guard !query.isEmpty else { return common }
        var ranked: [[Place]] = [[], [], [], []]
        for entry in entries {
            guard let rank = rank(entry, for: query) else { continue }
            ranked[rank].append(entry.place)
        }
        return Array(ranked.joined().prefix(Self.maxResults))
    }

    func biggestCity(in zoneID: String) -> Place? {
        entries.first { $0.place.zoneID == zoneID }?.place
    }

    /// True when every city of this country in the list shares one time zone.
    func hasOneZone(country: String) -> Bool {
        Set(entries.lazy.filter { $0.place.region == country }.map(\.place.zoneID)).count == 1
    }

    private func rank(_ entry: Entry, for query: String) -> Int? {
        if entry.name == query { return 0 }
        if entry.name.hasPrefix(query) { return 1 }
        if entry.region.hasPrefix(query) { return 2 }
        return "\(entry.name) \(entry.region)".contains(" " + query) ? 3 : nil
    }

    private static func plain(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en"))
            .trimmingCharacters(in: .whitespaces)
    }
}
