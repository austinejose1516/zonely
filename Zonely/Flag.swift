import SwiftUI

/// The flag of the country of a place, as an emoji.
enum Flag {
    /// Countries that have another name in the city list than in macOS.
    private static let otherNames = [
        "Aland Islands": "AX", "Antigua and Barbuda": "AG", "Bosnia and Herzegovina": "BA", "Cabo Verde": "CV", "China": "CN",
        "Cocos Islands": "CC", "Curacao": "CW", "DR Congo": "CD", "Ivory Coast": "CI", "Myanmar": "MM", "Palestinian Territory": "PS",
        "Pitcairn": "PN", "Republic of the Congo": "CG", "Reunion": "RE", "Saint Barthelemy": "BL", "Saint Eustatius and Saba": "BQ",
        "Saint Helena": "SH", "Saint Kitts and Nevis": "KN", "Saint Lucia": "LC", "Saint Martin": "MF", "Saint Pierre and Miquelon": "PM",
        "Saint Vincent and the Grenadines": "VC", "Sao Tome and Principe": "ST", "South Georgia and the South Sandwich Islands": "GS",
        "Svalbard and Jan Mayen": "SJ", "Timor Leste": "TL", "Trinidad and Tobago": "TT", "Turkey": "TR", "Turks and Caicos Islands": "TC",
        "UAE": "AE", "USA": "US", "Vatican": "VA", "Wallis and Futuna": "WF",
    ]

    private static let codes: [String: String] = {
        let english = Locale(identifier: "en")
        let countries = Locale.Region.isoRegions.map(\.identifier).filter { $0.count == 2 }.compactMap { code in
            english.localizedString(forRegionCode: code).map { ($0, code) }
        }
        return Dictionary(countries) { first, _ in first }.merging(otherNames) { _, other in other }
    }()

    static func emoji(of country: String) -> String? {
        guard let code = codes[country.trimmingCharacters(in: .whitespaces)] else { return nil }
        let letterToFlagLetter: UInt32 = 0x1F1E6 - 0x41 // from "A" to the flag letter "A". Two flag letters make one flag.
        return String(String.UnicodeScalarView(code.unicodeScalars.compactMap { Unicode.Scalar($0.value + letterToFlagLetter) }))
    }
}

/// Shows nothing when the country is not known.
struct FlagIcon: View {
    let place: Place
    let size: CGFloat

    var body: some View {
        if let flag = Flag.emoji(of: place.country) {
            Text(flag).font(.system(size: size)).fixedSize().accessibilityLabel(place.country)
        }
    }
}
