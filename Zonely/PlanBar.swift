import SwiftUI

/// The slider that moves the time in every place.
struct PlanBar: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text(title).font(.system(size: 13, weight: .semibold)).monospacedDigit()
                if model.mode == .list {
                    Button { model.mode = .editTime(model.home.id) } label: { Image(systemName: "pencil").font(.system(size: 12)) }
                        .buttonStyle(.plain)
                        .foregroundStyle(.quiet)
                        .help("Type an exact time")
                        .accessibilityLabel("Type an exact time")
                }
                Spacer()
                if model.isEditingTime {
                    hint("Return sets, Esc cancels")
                } else if model.isPlanning {
                    Button("Back to now") { withAnimation(.snappy) { model.plan(for: nil) } }
                        .buttonStyle(.glass)
                        .controlSize(.small)
                } else {
                    hint("Drag to see another time")
                }
            }
            .frame(height: 26)
            TimeSlider(model: model)
        }
        .padding(.horizontal, Layout.edge + Layout.inset)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .overlay(alignment: .top) { Divider() }
        .padding(.top, Layout.edge)
    }

    private var title: String {
        model.isPlanning ? TimeText.signedDuration(seconds: Int(model.secondsFromNow)) + " from now" : "Now"
    }

    private func hint(_ text: String) -> some View {
        Text(text).font(.system(size: 11.5)).foregroundStyle(.quiet).lineLimit(1)
    }
}

private struct TimeSlider: View {
    /// Below this speed the knob moves half as far. At full speed 1 point is about 10 minutes, too coarse for 5-minute stops.
    private static let slowSpeed: CGFloat = 120
    private static let slowFactor = 0.48
    private static let knob = CGSize(width: 36, height: 24)

    let model: AppModel
    @State private var width: CGFloat = 280
    @State private var dragged: TimeInterval?
    @State private var lastX: CGFloat = 0

    private var secondsPerPoint: Double { AppModel.sliderRange * 2 / width }

    var body: some View {
        ZStack {
            Capsule().fill(.primary.opacity(0.3)).frame(height: 4)
            Capsule().fill(.primary).frame(width: 2, height: 16)
            Capsule()
                .fill(.clear)
                .frame(width: Self.knob.width, height: Self.knob.height)
                .glassEffect(.regular.interactive(), in: .capsule)
                .offset(x: (dragged ?? model.secondsFromNow) / secondsPerPoint)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 32)
        .contentShape(.rect)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .gesture(drag)
        .accessibilityElement()
        .accessibilityLabel("Time slider")
        .accessibilityValue(model.isPlanning ? TimeText.signedDuration(seconds: Int(model.secondsFromNow)) + " from now" : "Now")
        .accessibilityAdjustableAction { model.step(forward: $0 == .increment) }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                if dragged == nil, model.isEditingTime { model.mode = .list }
                let isSlow = abs(value.velocity.width) < Self.slowSpeed
                let moved = (value.translation.width - lastX) * secondsPerPoint * (isSlow ? Self.slowFactor : 1)
                lastX = value.translation.width
                let position = min(max((dragged ?? model.secondsFromNow) + moved, -AppModel.sliderRange), AppModel.sliderRange)
                dragged = position
                model.slide(to: position)
            }
            .onEnded { _ in
                lastX = 0
                withAnimation(.snappy) { dragged = nil }
            }
    }
}
