import SwiftUI

extension ShapeStyle where Self == Color {
    /// Small text on glass. Stronger than `.secondary`, so it stays clear on any desktop.
    static var quiet: Color { .primary.opacity(0.72) }
    /// The smallest details, one step under `quiet`.
    static var faint: Color { .primary.opacity(0.58) }
    static var softFill: Color { .primary.opacity(0.08) }
    /// Lighter than an open place, so the two never look the same.
    static var hoverFill: Color { .primary.opacity(0.05) }
    static var openFill: Color { .primary.opacity(0.1) }
}

/// "9:41" with a small "am".
struct ClockText: View {
    let time: WallTime
    let is24Hour: Bool
    let size: CGFloat

    var body: some View {
        let parts = TimeText.parts(time, is24Hour: is24Hour)
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(parts.digits).font(.system(size: size, weight: .semibold))
            if let suffix = parts.suffix {
                Text(suffix).font(.system(size: max(12, size * 0.44), weight: .medium))
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// "‹ Yesterday" or "Tomorrow ›". Nothing for today.
struct DayTag: View {
    let time: PlaceTime

    var body: some View {
        if let text {
            Text(text)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 5)
                .frame(height: 15)
                .background(Color.primary.opacity(0.16), in: .rect(cornerRadius: 4)) // plain `.primary` would copy the grey of the text around it
                .fixedSize()
        }
    }

    private var text: String? {
        switch time.dayDifference {
        case 0: nil
        case -1: "‹ Yesterday"
        case 1: "Tomorrow ›"
        default: TimeText.date(day: time.wall.day)
        }
    }
}

/// The part of the day in a small capsule, so it does not read as part of the name. "Work" also has a green dot.
struct DayPartLabel: View {
    let part: DayPart

    var body: some View {
        HStack(spacing: 4) {
            if part == .work { Circle().fill(.green).frame(width: 6, height: 6) }
            Text(part.rawValue)
                .font(.system(size: 10.5, weight: part == .work ? .semibold : .medium))
                .foregroundStyle(part == .work ? Color.primary : .quiet)
        }
        .padding(.horizontal, 7)
        .frame(height: 16)
        .background(Color.primary.opacity(0.1), in: .capsule)
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

struct DayNightIcon: View {
    let isDay: Bool

    var body: some View {
        Image(systemName: isDay ? "sun.max.fill" : "moon.fill")
            .font(.system(size: 11.5))
            .frame(width: 14)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityLabel(isDay ? "Day" : "Night")
    }
}

struct NextSunLabel: View {
    let model: AppModel
    let time: PlaceTime

    var body: some View {
        if let next = time.sun.next {
            HStack(spacing: 4) {
                Image(systemName: next.isSunrise ? "sunrise" : "sunset")
                Text(model.clockText(WallTime(next.date, in: time.place.zone)))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(next.isSunrise ? "Next sunrise" : "Next sunset")
        } else {
            Text(time.sun.isUp ? "Sun is up all day" : "Dark all day")
        }
    }
}

/// The name of a place. "Rename" in the right-click menu turns it into a text box.
struct PlaceName: View {
    let model: AppModel
    let place: Place
    let size: CGFloat
    @Binding var isRenaming: Bool
    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        if isRenaming {
            TextField("Name", text: $draft)
                .textFieldStyle(.plain)
                .font(.system(size: size, weight: .semibold))
                .focused($isFocused)
                .onAppear { draft = place.name; isFocused = true }
                .onSubmit(finish)
                .onExitCommand { isRenaming = false }
                .onChange(of: isFocused) { _, isFocused in if !isFocused { finish() } }
        } else {
            Text(place.name).font(.system(size: size, weight: .semibold)).lineLimit(1)
        }
    }

    private func finish() {
        guard isRenaming else { return }
        model.rename(place, to: draft)
        isRenaming = false
    }
}
