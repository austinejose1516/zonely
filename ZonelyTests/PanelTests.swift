import AppKit
import SwiftUI
import Testing
@testable import Zonely

/// Opens the real panel far off the screen and sends it real events.
@MainActor
@Suite(.serialized)
struct PanelTests {
    private let model = AppModel(store: UserDefaults(suiteName: "test-\(UUID())")!, cities: .bundled())
    private let panel = GlassPanel()
    private static let windowSize = CGSize(width: Layout.shadowSpace.left + Layout.width + Layout.shadowSpace.right, height: 900)

    init() async throws {
        let host = NSHostingView(rootView: PanelWindowView(model: model) { [panel] size in panel.glassSize = size })
        host.sizingOptions = []
        panel.contentView = host
        panel.animationBehavior = .none
        panel.setFrame(NSRect(origin: NSPoint(x: -5000, y: -5000), size: Self.windowSize), display: true)
        panel.makeKeyAndOrderFront(nil)
        try await settle()
    }

    private func settle() async throws {
        try await Task.sleep(for: .milliseconds(150))
    }

    /// The position is counted from the top left corner of the glass.
    private func click(x: CGFloat, fromTop: CGFloat) async throws {
        // Another app can take the focus during a test. macOS then uses the first click only to activate the panel.
        if !panel.isKeyWindow { panel.makeKey() }
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: NSPoint(x: Layout.shadowSpace.left + x, y: panel.frame.height - Layout.shadowSpace.top - fromTop), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ))
            panel.sendEvent(event)
        }
        try await settle()
    }

    private func startTyping(_ text: String) async throws {
        try await click(x: 310, fromTop: 44) // the big time
        #expect(model.mode == .editTime(model.home.id))
        let editor = try #require(panel.firstResponder as? NSTextView)
        editor.selectAll(nil)
        editor.insertText(text, replacementRange: editor.selectedRange())
        try await settle()
    }

    @Test func clickOutsideKeepsAValidTime() async throws {
        defer { panel.close() }
        try await startTyping("3:07 pm")
        try await click(x: 60, fromTop: 449) // empty space next to "Now"
        #expect(model.mode == .list)
        #expect(model.clockText(WallTime(model.shown, in: model.home.zone)) == "3:07 pm")
    }

    @Test func clickOutsideDropsABadTime() async throws {
        defer { panel.close() }
        try await startTyping("29:00")
        try await click(x: 60, fromTop: 449)
        #expect(model.mode == .list)
        #expect(!model.isPlanning)
    }

    @Test func clickInsideKeepsTyping() async throws {
        defer { panel.close() }
        try await startTyping("3:07 pm")
        try await click(x: 310, fromTop: 44)
        #expect(model.mode == .editTime(model.home.id))
    }

    /// The digits, the gap before "am", above, below, and the right edge.
    @Test(arguments: [(260, 44), (322, 34), (310, 20), (310, 70), (344, 44)] as [(CGFloat, CGFloat)])
    func firstClickShowsACursor(x: CGFloat, fromTop: CGFloat) async throws {
        defer { panel.close() }
        #expect(!(panel.firstResponder is NSTextView))
        try await click(x: x, fromTop: fromTop)
        #expect(model.mode == .editTime(model.home.id))
        let editor = try #require(panel.firstResponder as? NSTextView)
        #expect(!editor.string.isEmpty)
        #expect(editor.selectedRange().length == 0)
    }

    /// Places are rows of 48 points with 8 points between them, under the box with your own time.
    @Test(arguments: [0, 3]) func anyPlaceCanBeEdited(row: Int) async throws {
        defer { panel.close() }
        let place = model.rows[row]
        try await click(x: 315, fromTop: 112 + CGFloat(row) * (Layout.rowHeight + Layout.rowGap))
        #expect(model.mode == .editTime(place.id))
        let editor = try #require(panel.firstResponder as? NSTextView)
        #expect(editor.string == model.clockText(WallTime(model.shown, in: place.zone)))
        for key in ["3", ":", "0", "7", "p", "m"] { editor.insertText(key, replacementRange: editor.selectedRange()) }
        try await settle()
        try await click(x: 60, fromTop: 449)
        #expect(model.mode == .list)
        #expect(model.clockText(WallTime(model.shown, in: place.zone)) == "3:07 pm")
    }

    @Test func clickOnAnotherTimeMovesTheTyping() async throws {
        defer { panel.close() }
        try await startTyping("3:07 pm")
        try await click(x: 315, fromTop: 112)
        #expect(model.mode == .editTime(model.rows[0].id))
        #expect(panel.firstResponder is NSTextView)
        #expect(model.clockText(WallTime(model.shown, in: model.home.zone)) == "3:07 pm")
    }

    @Test func editButtonShowsACursor() async throws {
        defer { panel.close() }
        model.mode = .editTime(model.home.id)
        try await settle()
        let editor = try #require(panel.firstResponder as? NSTextView)
        #expect(editor.selectedRange() == NSRange(location: editor.string.utf16.count, length: 0))
        editor.doCommand(by: #selector(NSResponder.moveUp))
        #expect(model.isPlanning)
        editor.doCommand(by: #selector(NSResponder.cancelOperation))
        try await settle()
        #expect(model.mode == .list)
        #expect(!model.isPlanning)
        #expect(!(panel.firstResponder is NSTextView))
    }

    @Test func firstKeyReplacesTheOldTime() async throws {
        defer { panel.close() }
        try await click(x: 310, fromTop: 44)
        let editor = try #require(panel.firstResponder as? NSTextView)
        for key in ["5", ":", "0", "7", "p"] {
            editor.insertText(key, replacementRange: editor.selectedRange())
            try await settle()
        }
        #expect(editor.string == "5:07p")
        #expect(model.clockText(WallTime(model.shown, in: model.home.zone)) == "5:07 pm")
    }

    @Test func clickOnARowShowsItsDetails() async throws {
        defer { panel.close() }
        let place = model.rows[0]
        try await click(x: 60, fromTop: 112)
        #expect(model.openPlaceID == place.id)
        #expect(model.mode == .list)
        try await click(x: 60, fromTop: 112)
        #expect(model.openPlaceID == nil)
    }

    @Test func onlyTheGlassGrowsWhenAPlaceOpens() async throws {
        defer { panel.close() }
        let frame = panel.frame, closed = panel.glassSize
        #expect(closed.width == Layout.width)
        withAnimation(.panel) { model.toggleDetails(of: model.rows[2]) }
        try await Task.sleep(for: .milliseconds(500))
        #expect(panel.glassSize.height == closed.height + PlaceDetails.height)
        #expect(panel.frame == frame)
        withAnimation(.panel) { model.toggleDetails(of: model.rows[2]) }
        try await Task.sleep(for: .milliseconds(500))
        #expect(panel.glassSize == closed)
        #expect(panel.frame == frame)
    }

    @Test func aClickNextToTheGlassCloses() async throws {
        defer { panel.close() }
        var closes = 0
        panel.onClickOutside = { closes += 1 }
        try await click(x: 60, fromTop: 112)
        #expect(closes == 0)
        try await click(x: 60, fromTop: panel.glassSize.height + 10)
        try await click(x: -10, fromTop: 112)
        #expect(closes == 2)
    }

    /// Ireland is the first row: its "Work" line, then the bar and the days.
    @Test func dragAndDayButtonsChangeTheWorkHours() async throws {
        defer { panel.close() }
        let detailsTop: CGFloat = 88 + Layout.rowHeight
        model.toggleDetails(of: model.rows[0])
        try await settle()
        try await click(x: 110, fromTop: detailsTop + 10)
        #expect(model.isEditingHours)
        let barLeft: CGFloat = 52, barWidth: CGFloat = 280
        let start = barLeft + barWidth * 9 / 24, quarter = barWidth / 96
        try await drag(from: start, to: start + quarter * 3, fromTop: detailsTop + 20 + 4 + 13)
        #expect(model.rows[0].workHours == WorkHours(start: 585, end: 1020))
        let rightArrow = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.function, .numericPad], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: panel.windowNumber, context: nil, characters: "\u{F703}", charactersIgnoringModifiers: "\u{F703}", isARepeat: false, keyCode: 124
        ))
        var keysForTheSlider = 0
        panel.onKey = { _ in keysForTheSlider += 1; return true }
        panel.sendEvent(rightArrow)
        try await settle()
        #expect(model.rows[0].workHours.start == 600)
        #expect(keysForTheSlider == 0)
        #expect(!model.isPlanning)
        try await click(x: 44 + 296 - 17, fromTop: detailsTop + 20 + 4 + 40 + 9 + 12) // Sunday
        #expect(model.rows[0].workDaysText == "Sun–Fri")
        #expect(model.openPlaceID == model.rows[0].id)
    }

    @Test func dragAHandleChangesTheOrder() async throws {
        defer { panel.close() }
        let names = model.rows.map(\.name)
        let step = Layout.rowHeight + Layout.rowGap
        try await dragDown(from: 112, by: step * 2)
        #expect(model.rows.map(\.name) == names) // no handle before "Edit order"
        model.startOrdering()
        try await settle()
        try await click(x: 60, fromTop: 112)
        try await click(x: 315, fromTop: 112)
        try await click(x: 310, fromTop: 44)
        #expect(model.mode == .order)
        #expect(model.openPlaceID == nil)
        try await dragDown(from: 112, by: step * 2 + 6)
        #expect(model.rows.map(\.name) == [names[1], names[2], names[0]] + names[3...])
        try await dragDown(from: 112 + step * 2, by: -step * 9) // past the top
        #expect(model.rows.map(\.name) == names)
        #expect(model.mode == .order)
        let downArrow = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.function, .numericPad], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: panel.windowNumber, context: nil, characters: "\u{F701}", charactersIgnoringModifiers: "\u{F701}", isARepeat: false, keyCode: 125
        ))
        panel.sendEvent(downArrow) // the dragged handle has the focus
        try await settle()
        #expect(model.rows.map(\.name) == [names[1], names[0]] + names[2...])
    }

    private func dragDown(from top: CGFloat, by distance: CGFloat) async throws {
        try await drag([0, distance / 2, distance].map { CGPoint(x: 27, y: top + $0) })
    }

    private func drag(from start: CGFloat, to end: CGFloat, fromTop: CGFloat) async throws {
        try await drag([start, (start + end) / 2, end].map { CGPoint(x: $0, y: fromTop) })
    }

    /// Presses at the first point, moves through the others and lets go at the last one.
    private func drag(_ points: [CGPoint]) async throws {
        if !panel.isKeyWindow { panel.makeKey() }
        let steps = [(NSEvent.EventType.leftMouseDown, points[0])] + points.dropFirst().map { (.leftMouseDragged, $0) } + [(.leftMouseUp, points[points.count - 1])]
        for (type, point) in steps {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: NSPoint(x: Layout.shadowSpace.left + point.x, y: panel.frame.height - Layout.shadowSpace.top - point.y),
                modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ))
            panel.sendEvent(event)
            try await Task.sleep(for: .milliseconds(30))
        }
        try await settle()
    }
}
