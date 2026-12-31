import SwiftUI

extension ShapeStyle where Self == Color {
    /// Small text on glass. Stronger than `.secondary`, so it stays clear on any desktop.
    static var quiet: Color { .primary.opacity(0.72) }
    static var softFill: Color { .primary.opacity(0.08) }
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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let text {
            Text(text)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(colorScheme == .dark ? .black : .white)
                .padding(.horizontal, 5)
                .frame(height: 15)
                .background(Color.primary, in: .rect(cornerRadius: 4)) // plain `.primary` would copy the grey of the text around it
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
