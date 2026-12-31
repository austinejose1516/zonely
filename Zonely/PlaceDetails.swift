import SwiftUI

/// The open part of a row: what is normal in this place. Small and light, so it stays under the time.
struct PlaceDetails: View {
    private static let lineHeight: CGFloat = 20
    private static let bottomSpace: CGFloat = 10
    private static let labelWidth: CGFloat = 42
    /// The labels start under the name of the place, after the sun or moon.
    private static let indent: CGFloat = 24
    static let height = lineHeight * 3 + bottomSpace

    /// Zero for a closed place.
    static func height(of place: Place, in model: AppModel) -> CGFloat {
        guard model.openPlaceID == place.id else { return 0 }
        return height + (model.isEditingHours ? WorkHoursEditor.height : 0)
    }

    let model: AppModel
    let time: PlaceTime

    private var place: Place { time.place }

    var body: some View {
        VStack(spacing: 0) {
            line("Work", note: place.workStatusText(at: model.shown)) { hoursButton }
            if model.isEditingHours { WorkHoursEditor(model: model, place: place) }
            sunLine
            clockLine
        }
        .font(.system(size: 11.5))
        .monospacedDigit()
        .lineLimit(1)
        .foregroundStyle(.quiet)
        .padding(.leading, Layout.inset + Self.indent)
        .padding(.trailing, Layout.inset)
        .padding(.bottom, Self.bottomSpace)
        .frame(height: Self.height(of: place, in: model), alignment: .top)
    }

    private var hoursButton: some View {
        let hours = place.workHours
        let text = [hours.start, hours.end].map { TimeText.minuteOfDay($0, is24Hour: model.is24Hour) }.joined(separator: " – ")
        return Button { withAnimation(.panel) { model.isEditingHours.toggle() } } label: {
            HStack(spacing: 0) {
                Text(text).underline(pattern: .dot)
                Text(", " + place.workDaysText)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .help("Usual work hours. Click to change them.")
        .accessibilityLabel("Work hours, \(text), \(place.workDaysText)")
    }

    @ViewBuilder
    private var sunLine: some View {
        let noon = WallTime.date(day: time.wall.day, hour: 12, minute: 0, in: place.zone)
        if let sun = Sun.daylight(near: noon, latitude: place.latitude, longitude: place.longitude) {
            line("Sun", note: TimeText.duration(seconds: Int(sun.duration)) + " of light") {
                Text(clock(sun.start) + " – " + clock(sun.end))
            }
        } else {
            line("Sun", note: "") { Text(time.sun.isUp ? "Up all day" : "Dark all day") }
        }
    }

    @ViewBuilder
    private var clockLine: some View {
        if let change = place.nextClockChange(after: model.shown) {
            let wall = WallTime(change.date, in: place.zone)
            let difference = wall.offset - WallTime(change.date, in: model.home.zone).offset
            line("Clocks", note: "then " + (difference == 0 ? "same time" : TimeText.signedDuration(seconds: difference))) {
                Text("\(TimeText.signedDuration(seconds: change.shift)) on \(TimeText.date(day: wall.day))")
            }
        } else {
            line("Clocks", note: "") { Text("No change") }
        }
    }

    private func clock(_ date: Date) -> String { model.clockText(WallTime(date, in: place.zone)) }

    private func line(_ label: String, note: String, @ViewBuilder text: () -> some View) -> some View {
        HStack(spacing: 6) {
            Text(label).foregroundStyle(.faint).frame(width: Self.labelWidth, alignment: .leading)
            text()
            Spacer(minLength: 4)
            Text(note).foregroundStyle(.faint)
        }
        .frame(height: Self.lineHeight)
    }
}
