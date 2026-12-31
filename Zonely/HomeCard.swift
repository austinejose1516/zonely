import SwiftUI

/// Your own time, in its own box at the top. Click the time to type an exact one.
struct HomeCard: View {
    let model: AppModel
    @State private var isHovered = false
    @State private var isRenaming = false

    var body: some View {
        let time = model.time(for: model.home)
        HStack(spacing: 10) {
            DayNightIcon(isDay: time.sun.isUp)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    PlaceName(model: model, place: time.place, size: 17, isRenaming: $isRenaming)
                    if !isRenaming {
                        Image(systemName: "house").font(.system(size: 11, weight: .medium)).accessibilityLabel("Your place")
                    }
                }
                details(time)
            }
            Spacer(minLength: 4)
            if model.mode == .editTime {
                TimeField(model: model)
            } else {
                Button { model.mode = .editTime } label: {
                    ClockText(time: time.wall, is24Hour: model.is24Hour, size: 34)
                        .frame(minWidth: 126, maxHeight: .infinity, alignment: .trailing)
                        .padding(.trailing, Layout.inset)
                        .contentShape(.rect) // the space around the digits is clickable too
                }
                .buttonStyle(.plain)
                .padding(.trailing, -Layout.inset)
                .help("Click to type a time")
            }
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
            if isHovered, model.mode != .editTime {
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

/// The box for an exact time. All places follow while you type.
private struct TimeField: View {
    let model: AppModel
    @State private var text = ""
    @State private var plannedBefore: Date?
    @State private var selection: TextSelection?
    /// The time we filled in. The first key typed after it replaces it.
    @State private var filledText: String?
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("3:07 pm", text: $text, selection: $selection)
            .textFieldStyle(.plain)
            .font(.system(size: 24, weight: .semibold))
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .padding(.horizontal, 8)
            .frame(width: 126, height: 40)
            .background(.background.opacity(0.7), in: .rect(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(isValid ? Color.primary : .orange, lineWidth: 1.5) }
            .padding(.trailing, -6)
            .focused($isFocused)
            .accessibilityLabel(isValid ? "Your time" : "Your time. Not a valid time")
            .onAppear(perform: start)
            .onChange(of: text) { old, new in textChanged(from: old, to: new) }
            .onSubmit { if isValid { finish(isKept: true) } }
            .onExitCommand { finish(isKept: false) }
            .onKeyPress(.upArrow) { nudge(minutes: 1) }
            .onKeyPress(.downArrow) { nudge(minutes: -1) }
            .onChange(of: isFocused) { _, isFocused in
                // macOS selects all the text here. Show a cursor at the end instead.
                if isFocused { moveCursorToEnd() } else { finish(isKept: isValid) }
            }
    }

    private var typedDate: Date? {
        // The arrow keys can go back in time. Typed text always means the next such time.
        if text == model.clockText(WallTime(model.shown, in: model.home.zone)) { return model.shown.flooredToMinute }
        return TypedTime.next(text, after: model.now, in: model.home.zone, is24Hour: model.is24Hour)
    }

    private var isValid: Bool { typedDate != nil }

    private func start() {
        plannedBefore = model.planned
        fillShownTime()
        isFocused = true
    }

    private func fillShownTime() {
        text = model.clockText(WallTime(model.shown, in: model.home.zone))
        filledText = text
    }

    private func moveCursorToEnd() {
        selection = TextSelection(insertionPoint: text.endIndex)
    }

    private func textChanged(from old: String, to new: String) {
        if new != filledText {
            let isKeyAtEnd = old == filledText && new.dropLast() == old
            filledText = nil
            if isKeyAtEnd { text = String(new.suffix(1)) }
        }
        model.plan(for: typedDate ?? plannedBefore)
    }

    private func nudge(minutes: Double) -> KeyPress.Result {
        model.plan(for: model.shown.flooredToMinute + minutes * 60)
        fillShownTime()
        moveCursorToEnd()
        return .handled
    }

    private func finish(isKept: Bool) {
        guard model.mode == .editTime else { return }
        if !isKept { model.plan(for: plannedBefore) }
        model.mode = .list
    }
}
