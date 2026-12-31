import SwiftUI

struct PlaceRow: View {
    let model: AppModel
    let time: PlaceTime
    @State private var isHovered = false
    @State private var isRenaming = false
    @State private var isFlashing = false

    var body: some View {
        HStack(spacing: 10) {
            DayNightIcon(isDay: time.sun.isUp)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    PlaceName(model: model, place: time.place, size: 13.5, isRenaming: $isRenaming)
                    if time.place.isFavourite, !isRenaming {
                        Image(systemName: "star.fill").font(.system(size: 10)).accessibilityLabel("Favourite")
                    }
                }
                details
            }
            Spacer(minLength: 4)
            EditableTime(model: model, place: time.place, size: 22, clickMargin: 8)
        }
        .padding(.horizontal, Layout.inset)
        .frame(height: Layout.rowHeight)
        .background(isHovered || isFlashing ? .softFill : .clear, in: .rect(cornerRadius: 10))
        .contentShape(.rect)
        .padding(.horizontal, Layout.edge)
        .onHover { isHovered = $0 }
        .onAppear(perform: flashIfNew)
        .contextMenu {
            Button("Rename") { isRenaming = true }
            Button(time.place.isFavourite ? "Remove from menu bar" : "Show in menu bar") { model.toggleFavourite(time.place) }
            Divider()
            Button("Remove", role: .destructive) { withAnimation(.snappy) { model.remove(time.place) } }
        }
    }

    private var details: some View {
        HStack(spacing: 6) {
            DayTag(time: time)
            if isHovered {
                NextSunLabel(model: model, time: time)
            } else {
                Text(time.secondsFromHome == 0 ? "Same time" : TimeText.signedDuration(seconds: time.secondsFromHome))
            }
        }
        .font(.system(size: 11.5))
        .monospacedDigit()
        .foregroundStyle(.quiet)
        .frame(height: 15)
        .lineLimit(1)
    }

    /// One short flash, so a new place is easy to find but does not look selected.
    private func flashIfNew() {
        guard model.newPlaceID == time.place.id else { return }
        isFlashing = true
        withAnimation(.easeOut(duration: 1).delay(0.6)) { isFlashing = false }
    }
}
