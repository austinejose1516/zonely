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
    private static let slowSpeed: CGFloat = 80
    /// Between the two speeds the change is gradual, so the knob does not jerk.
    private static let fullSpeed: CGFloat = 240
    private static let slowFactor = 0.48
    /// The shortest time between two taps of the trackpad. Closer taps feel like one long buzz.
    private static let tapGap: TimeInterval = 0.04
    private static let knob = CGSize(width: 36, height: 24)
    private static let activeKnob = CGSize(width: 46, height: 30)
    private static let drop = CGSize(width: 22, height: 22)
    /// Closer than this, the drop and the knob melt into one piece of glass.
    private static let meltDistance: CGFloat = 30

    let model: AppModel
    @State private var width: CGFloat = 280
    @State private var dragged: TimeInterval?
    @State private var lastX: CGFloat = 0
    @State private var isHovered = false
    @State private var lastTap: TimeInterval = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var secondsPerPoint: Double { AppModel.sliderRange * 2 / width }
    private var knobOffset: CGFloat { (dragged ?? model.secondsFromNow) / secondsPerPoint }
    /// The pointer is on the knob, or the knob moves.
    private var isActive: Bool { isHovered || dragged != nil }

    var body: some View {
        ZStack {
            Capsule().fill(.primary.opacity(0.3)).frame(height: 4)
            Capsule().fill(.primary).frame(width: 2, height: 16)
            glass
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

    /// The knob, and a drop of glass that hides in it. In a fast move the drop falls behind, then melts back in.
    private var glass: some View {
        let activity: Double = isActive ? 1 : 0
        let grow = Animation.spring(duration: 0.5, bounce: 0.4)
        let activeSize = reduceMotion ? Self.knob : Self.activeKnob
        return GlassEffectContainer(spacing: Self.meltDistance) {
            ZStack {
                LiveGlass(activity: activity, size: Self.drop, activeSize: Self.drop)
                    .animation(grow, value: isActive)
                    .offset(x: knobOffset)
                    .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: knobOffset)
                LiveGlass(activity: activity, size: Self.knob, activeSize: activeSize)
                    .animation(grow, value: isActive)
                    .contentShape(.capsule)
                    .onHover { isHovered = $0 }
                    .pointerStyle(dragged == nil ? .grabIdle : .grabActive)
                    .offset(x: knobOffset)
                    // in a drag, just enough to round off the steps of the mouse
                    .animation(dragged == nil ? .smooth(duration: 0.4) : .interactiveSpring(response: 0.12, dampingFraction: 1), value: knobOffset)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// One light tap on a trackpad that can do it. A mouse does nothing.
    private func tap() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastTap >= Self.tapGap else { return }
        lastTap = now
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    private static func factor(speed: CGFloat) -> Double {
        let part = min(max((speed - slowSpeed) / (fullSpeed - slowSpeed), 0), 1)
        return slowFactor + (1 - slowFactor) * part
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                if dragged == nil, model.isEditingTime { model.mode = .list }
                let speed = abs(value.velocity.width)
                let moved = (value.translation.width - lastX) * secondsPerPoint * Self.factor(speed: speed)
                lastX = value.translation.width
                let position = min(max((dragged ?? model.secondsFromNow) + moved, -AppModel.sliderRange), AppModel.sliderRange)
                dragged = position
                let before = model.shown
                model.slide(to: position)
                if TapStep(speed: speed).isReached(from: before, to: model.shown) { tap() }
            }
            .onEnded { _ in
                lastX = 0
                withAnimation(.snappy) { dragged = nil }
            }
    }
}

/// How often the trackpad taps in a drag. A faster drag gets fewer taps, so you can still feel each one.
enum TapStep: TimeInterval {
    case slow = 300, medium = 900, fast = 1800

    /// In points per second. 1 point is about 9 minutes at full speed.
    init(speed: CGFloat) {
        self = speed < 25 ? .slow : speed < 80 ? .medium : .fast
    }

    /// True when the move lands on a step of the clock or passes one. Leaving one does not count.
    func isReached(from old: Date, to new: Date) -> Bool {
        let old = old.timeIntervalSince1970 / rawValue, new = new.timeIntervalSince1970 / rawValue
        return new > old ? new.rounded(.down) > old.rounded(.down) : new.rounded(.up) < old.rounded(.up)
    }
}

/// Glass that grows and changes its shade between rest (0) and active (1).
/// It sets the size again in each frame. Glass in a container jumps when only its frame is animated.
private struct LiveGlass: View, Animatable {
    private static let activeTint = 0.22

    var activity: Double
    let size: CGSize
    let activeSize: CGSize

    nonisolated var animatableData: Double {
        get { activity }
        set { activity = newValue }
    }

    var body: some View {
        Color.clear
            .frame(
                width: size.width + (activeSize.width - size.width) * activity,
                height: size.height + (activeSize.height - size.height) * activity
            )
            .glassEffect(.regular.tint(.primary.opacity(Self.activeTint * min(max(activity, 0), 1))).interactive(), in: .capsule)
    }
}
