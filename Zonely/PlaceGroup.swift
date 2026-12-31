import SwiftUI

/// Favourites, or all the other places. In "Edit order", a place moves only inside its own group.
struct PlaceGroup: View {
    private static let space = "group"

    let model: AppModel
    let places: [Place]
    /// Called with the place that is now at the spot of the dragged one, so a long list can scroll there.
    let onReach: (Place) -> Void
    @State private var lifted: UUID?
    @State private var liftedOffset: CGFloat = 0
    /// Where the lifted place goes when you let go.
    @State private var target = 0

    private var rowStep: CGFloat { (places.first.map(Layout.rowHeight) ?? 0) + Layout.rowGap }

    var body: some View {
        VStack(spacing: Layout.rowGap) {
            ForEach(Array(places.enumerated()), id: \.element.id) { index, place in
                PlaceRow(model: model, time: model.time(for: place), isLifted: lifted == place.id, handle: handle(of: place, at: index))
                    .id(place.id)
                    .offset(y: offset(of: place, at: index))
                    .zIndex(lifted == place.id ? 1 : 0)
            }
        }
        .coordinateSpace(.named(Self.space))
        .onChange(of: model.mode) { lifted = nil } // the panel can close during a drag
    }

    private func handle(of place: Place, at index: Int) -> OrderHandle {
        OrderHandle(
            name: place.name, space: .named(Self.space),
            onDrag: { drag(place, from: index, by: $0) },
            onDrop: { drop(place) },
            onStep: { step in withAnimation(.panel) { model.move(place, to: index + step) } }
        )
    }

    private func offset(of place: Place, at index: Int) -> CGFloat {
        guard let lifted, let start = places.firstIndex(where: { $0.id == lifted }) else { return 0 }
        if place.id == lifted { return liftedOffset }
        if index > start, index <= target { return -rowStep }
        if index < start, index >= target { return rowStep }
        return 0
    }

    private func drag(_ place: Place, from index: Int, by distance: CGFloat) {
        if lifted != place.id {
            lifted = place.id
            target = index
        }
        liftedOffset = min(max(distance, -CGFloat(index) * rowStep), CGFloat(places.count - 1 - index) * rowStep)
        let newTarget = index + Int((liftedOffset / rowStep).rounded())
        guard newTarget != target else { return }
        withAnimation(.panel) { target = newTarget }
        onReach(places[newTarget])
    }

    private func drop(_ place: Place) {
        guard lifted == place.id else { return }
        withAnimation(.panel) {
            model.move(place, to: target)
            lifted = nil
        }
    }
}

/// Three lines to drag a place up or down. The ↑ ↓ keys move it too.
struct OrderHandle: View {
    let name: String
    let space: NamedCoordinateSpace
    let onDrag: (CGFloat) -> Void
    let onDrop: () -> Void
    let onStep: (Int) -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(isFocused ? Color.primary : .quiet)
            .frame(width: 14, height: 28)
            .background { if isFocused { RoundedRectangle(cornerRadius: 6).fill(.openFill).padding(.horizontal, -6) } }
            .frame(maxHeight: .infinity)
            .padding(.horizontal, Layout.inset) // easier to grab than the lines alone
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: space) // the handle moves, so its own space moves too
                    .onChanged { onDrag($0.translation.height) }
                    .onEnded { _ in onDrop() }
            )
            .focusable()
            .focused($isFocused)
            .focusEffectDisabled()
            .onKeyPress(.upArrow) { onStep(-1); return .handled }
            .onKeyPress(.downArrow) { onStep(1); return .handled }
            .pointerStyle(.grabIdle)
            .padding(.horizontal, -Layout.inset)
            .accessibilityElement()
            .accessibilityLabel("Order of \(name)")
            .accessibilityAdjustableAction { onStep($0 == .increment ? -1 : 1) }
    }
}
