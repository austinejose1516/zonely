import SwiftUI

/// Your own time, in its own box at the top. The time is a text box, like in every row.
struct HomeCard: View {
    let model: AppModel
    @State private var isHovered = false
    @State private var isRenaming = false

    var body: some View {
        let time = model.time(for: model.home)
        HStack(spacing: 10) {
            DayNightIcon(isDay: time.sun.isUp)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    FlagIcon(place: time.place, size: 16)
                    PlaceName(model: model, place: time.place, size: 17, isRenaming: $isRenaming)
                    if !isRenaming {
                        Image(systemName: "house").font(.system(size: 11, weight: .medium)).accessibilityLabel("Your place")
                    }
                }
                details(time)
            }
            Spacer(minLength: 4)
            EditableTime(model: model, place: time.place, size: 34, clickMargin: 14)
                .allowsHitTesting(model.mode != .order)
        }
        .padding(.horizontal, Layout.inset)
        .frame(height: 72)
        .background(.softFill, in: .rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.18), lineWidth: 0.75) }
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .contextMenu { Button("Rename") { isRenaming = true } }
    }

    @ViewBuilder
    private func details(_ time: PlaceTime) -> some View {
        let isNextToToday = abs(time.dayDifference) == 1
        HStack(spacing: 6) {
            if isHovered, !model.isEditingTime {
                NextSunLabel(model: model, time: time)
            } else {
                Text(TimeText.date(day: time.wall.day, isShort: isNextToToday)).fixedSize()
                if isNextToToday { DayTag(time: time) }
            }
        }
        .font(.system(size: 13))
        .monospacedDigit()
        .foregroundStyle(.quiet)
        .frame(height: 17)
        .lineLimit(1)
    }
}
