import SwiftUI

struct PlaceRow: View {
    let model: AppModel
    let time: PlaceTime
    let isLifted: Bool
    let handle: OrderHandle
    @State private var isHovered = false
    @State private var isRenaming = false
    @State private var isFlashing = false

    private var isFavourite: Bool { time.place.isFavourite }
    private var isOrdering: Bool { model.mode == .order }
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
        .background {
            // blurred, so the text of the places under it is not readable through it
            if isLifted { RoundedRectangle(cornerRadius: 10).fill(.thickMaterial).shadow(color: .black.opacity(0.3), radius: 8, y: 3) }
        }
        .contentShape(.rect)
        .onTapGesture {
            guard !isOrdering else { return }
            withAnimation(.panel) { model.toggleDetails(of: time.place) }
        }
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
            if isOrdering {
                handle
            } else {
                DayNightIcon(isDay: time.sun.isUp).foregroundStyle(ink)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    FlagIcon(place: time.place, size: isFavourite ? 15 : 13.5).opacity(strength)
                    PlaceName(model: model, place: time.place, size: isFavourite ? 15 : 13.5, isRenaming: $isRenaming)
                        .foregroundStyle(isRenaming ? .primary : ink)
                    if !isRenaming { DayPartLabel(part: time.dayPart) }
                }
                details
            }
            Spacer(minLength: 4)
            EditableTime(model: model, place: time.place, size: isFavourite ? 24 : 22, clickMargin: 8)
                .opacity(strength)
                .allowsHitTesting(!isOrdering)
        }
        .padding(.horizontal, Layout.inset)
        .frame(height: Layout.rowHeight(of: time.place))
    }

    private var details: some View {
        HStack(spacing: 6) {
            DayTag(time: time)
            Text(TimeText.difference(seconds: time.secondsFromHome))
            if (isHovered && !isOrdering) || isOpen {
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
