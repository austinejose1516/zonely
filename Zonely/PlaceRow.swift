import SwiftUI

struct PlaceRow: View {
    let model: AppModel
    let time: PlaceTime
    @State private var isHovered = false
    @State private var isRenaming = false
    @State private var isFlashing = false

    private var isFavourite: Bool { time.place.isFavourite }
    private var isOpen: Bool { model.openPlaceID == time.id }

    private var fill: Color {
        if isOpen || isFlashing { return .openFill }
        return isHovered ? .hoverFill : .clear
    }

    /// Glass ignores `.opacity` on text and symbols, so they get a lighter colour.
    private var ink: Color { .primary.opacity(strength) }

    /// Places at night step back. The one you type in is always clear.
    private var strength: Double {
        if model.mode == .editTime(time.place.id) { return 1 }
        return switch time.dayPart {
        case .work: 1
        case .early, .late, .weekend: 0.85
        case .night: 0.6
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            summary
            if isOpen { PlaceDetails(model: model, time: time) }
        }
        .frame(height: Layout.rowHeight(of: time.place) + PlaceDetails.height(of: time.place, in: model), alignment: .top)
        .clipShape(.rect(cornerRadius: 10)) // the details appear as the row grows, not over the next place
        .background(fill, in: .rect(cornerRadius: 10))
        .contentShape(.rect)
        .onTapGesture { withAnimation(.panel) { model.toggleDetails(of: time.place) } }
        .padding(.horizontal, Layout.edge)
        .onHover { isHovered = $0 }
        .onAppear(perform: flashIfNew)
        .contextMenu {
            Button("Rename") { isRenaming = true }
            Button(isFavourite ? "Remove from favourites" : "Favourite: on top and in menu bar") {
                withAnimation(.panel) { model.toggleFavourite(time.place) }
            }
            Divider()
            Button("Remove", role: .destructive) { withAnimation(.panel) { model.remove(time.place) } }
        }
        .accessibilityAction(named: isOpen ? "Hide details" : "Show details") { model.toggleDetails(of: time.place) }
    }

    private var summary: some View {
        HStack(spacing: 10) {
            DayNightIcon(isDay: time.sun.isUp).foregroundStyle(ink)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    PlaceName(model: model, place: time.place, size: isFavourite ? 15 : 13.5, isRenaming: $isRenaming)
                        .foregroundStyle(isRenaming ? .primary : ink)
                    if !isRenaming { DayPartLabel(part: time.dayPart) }
                }
                details
            }
            Spacer(minLength: 4)
            EditableTime(model: model, place: time.place, size: isFavourite ? 24 : 22, clickMargin: 8)
                .opacity(strength)
        }
        .padding(.horizontal, Layout.inset)
        .frame(height: Layout.rowHeight(of: time.place))
    }

    private var details: some View {
        HStack(spacing: 6) {
            DayTag(time: time)
            Text(TimeText.difference(seconds: time.secondsFromHome))
            if isHovered || isOpen {
                Image(systemName: isOpen ? "chevron.up" : "chevron.down").font(.system(size: 9, weight: .semibold)).accessibilityHidden(true)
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
