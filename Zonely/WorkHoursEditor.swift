import SwiftUI

/// Sets the work hours and work days of one place. It opens under the "Work" line.
struct WorkHoursEditor: View {
    private static let weekFromMonday = [4, 5, 6, 0, 1, 2, 3] // day 0 is Thursday
    private static let topSpace: CGFloat = 4
    private static let gap: CGFloat = 9
    private static let dayHeight: CGFloat = 24
    private static let doneHeight: CGFloat = 22
    private static let bottomSpace: CGFloat = 8
    static let height = topSpace + WorkHoursBar.height + gap + dayHeight + gap + doneHeight + bottomSpace

    let model: AppModel
    let place: Place
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: Self.gap) {
            WorkHoursBar(model: model, place: place)
            days
            footer
        }
        .padding(.top, Self.topSpace)
        .padding(.bottom, Self.bottomSpace)
        .frame(height: Self.height)
        .contentShape(.rect)
        .onTapGesture {} // a click between the controls must not close the place
    }

    private var days: some View {
        HStack(spacing: 0) {
            ForEach(Self.weekFromMonday, id: \.self) { day in
                if day != Self.weekFromMonday.first { Spacer(minLength: 0) }
                dayButton(day)
            }
        }
    }

    private func dayButton(_ day: Int) -> some View {
        let isOn = !place.daysOff.contains(day)
        return Button { model.toggleWorkDay(day, for: place) } label: {
            Text(TimeText.weekday(day))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isOn ? (colorScheme == .dark ? Color.black : .white) : .faint)
                .frame(width: 34, height: Self.dayHeight)
                .background(Color.primary.opacity(isOn ? 0.8 : 0.08), in: .rect(cornerRadius: 7))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var footer: some View {
        HStack {
            if place.hasOwnWork {
                Button("Back to usual hours") { model.resetWork(for: place) }.buttonStyle(.plain).foregroundStyle(.faint)
            }
            Spacer()
            Button { withAnimation(.panel) { model.isEditingHours = false } } label: {
                Text("Done")
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 10)
                    .frame(height: Self.doneHeight)
                    .background(.softFill, in: .rect(cornerRadius: 7))
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .frame(height: Self.doneHeight)
    }
}

/// The whole day as a bar. Drag the start or the end of the green part.
private struct WorkHoursBar: View {
    private static let barHeight: CGFloat = 26
    private static let scaleHeight: CGFloat = 14
    private static let handle = CGSize(width: 16, height: 22)
    private static let grabWidth: CGFloat = 28
    static let height = barHeight + scaleHeight

    let model: AppModel
    let place: Place
    @State private var width: CGFloat = 280
    @State private var minuteBeforeDrag: Int?
    @FocusState private var focusedEdge: WorkHours.Edge?

    var body: some View {
        let hours = place.workHours
        VStack(spacing: 0) {
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.14)).frame(height: 6)
                Capsule().fill(.green).frame(width: x(hours.end) - x(hours.start), height: 6).offset(x: x(hours.start))
                handle(.start)
                handle(.end)
            }
            .frame(height: Self.barHeight)
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
            scale
        }
        .padding(.horizontal, Self.handle.width / 2)
    }

    private func x(_ minute: Int) -> CGFloat { width * CGFloat(minute) / CGFloat(WorkHours.dayMinutes) }

    private func handle(_ edge: WorkHours.Edge) -> some View {
        let minute = place.workHours[edge]
        return Capsule()
            .fill(.white)
            .frame(width: Self.handle.width, height: Self.handle.height)
            .overlay { Capsule().strokeBorder(.black.opacity(focusedEdge == edge ? 0.7 : 0.2), lineWidth: focusedEdge == edge ? 1.5 : 0.75) }
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            .frame(width: Self.grabWidth, height: Self.barHeight)
            .contentShape(.rect)
            .pointerStyle(.columnResize)
            .focusable()
            .focused($focusedEdge, equals: edge)
            .focusEffectDisabled()
            .onKeyPress(.leftArrow) { move(edge, to: minute - WorkHours.step) }
            .onKeyPress(.rightArrow) { move(edge, to: minute + WorkHours.step) }
            .gesture(drag(edge))
            .offset(x: x(minute) - Self.grabWidth / 2)
            .accessibilityElement()
            .accessibilityLabel(edge == .start ? "Work starts" : "Work ends")
            .accessibilityValue(TimeText.minuteOfDay(minute, is24Hour: model.is24Hour))
            .accessibilityAdjustableAction { _ = move(edge, to: minute + ($0 == .increment ? 1 : -1) * WorkHours.step) }
    }

    private func drag(_ edge: WorkHours.Edge) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global) // the handle moves, so its own space moves too
            .onChanged { value in
                focusedEdge = edge
                let start = minuteBeforeDrag ?? place.workHours[edge]
                minuteBeforeDrag = start
                _ = move(edge, to: start + Int((value.translation.width / width * CGFloat(WorkHours.dayMinutes)).rounded()))
            }
            .onEnded { _ in minuteBeforeDrag = nil }
    }

    private func move(_ edge: WorkHours.Edge, to minute: Int) -> KeyPress.Result {
        let hours = place.workHours.moving(edge, to: minute)
        if hours != place.workHours { model.setWorkHours(hours, for: place) }
        return .handled
    }

    private var scale: some View {
        ZStack(alignment: .leading) {
            ForEach([0, 6, 12, 18, 24], id: \.self) { hour in
                Text(TimeText.minuteOfDay(hour * 60, is24Hour: model.is24Hour))
                    .font(.system(size: 10))
                    .foregroundStyle(.faint)
                    .fixedSize()
                    .frame(width: 0)
                    .offset(x: x(hour * 60))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Self.scaleHeight)
        .accessibilityHidden(true)
    }
}
