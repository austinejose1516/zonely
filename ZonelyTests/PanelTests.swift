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

    init() async throws {
        let host = NSHostingView(rootView: PanelView(model: model) { _ in })
        panel.contentView = host
        panel.animationBehavior = .none
        panel.setFrame(NSRect(origin: NSPoint(x: -5000, y: -5000), size: host.fittingSize), display: true)
        panel.makeKeyAndOrderFront(nil)
        try await settle()
    }

    private func settle() async throws {
        try await Task.sleep(for: .milliseconds(150))
    }

    private func click(x: CGFloat, fromTop: CGFloat) async throws {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: NSPoint(x: x, y: panel.frame.height - fromTop), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ))
            panel.sendEvent(event)
        }
        try await settle()
    }

    private func startTyping(_ text: String) async throws {
        try await click(x: 270, fromTop: 44) // the big time
        #expect(model.mode == .editTime(model.home.id))
        let editor = try #require(panel.firstResponder as? NSTextView)
        editor.selectAll(nil)
        editor.insertText(text, replacementRange: editor.selectedRange())
        try await settle()
    }

    @Test func clickOutsideKeepsAValidTime() async throws {
        defer { panel.close() }
        try await startTyping("3:07 pm")
        try await click(x: 60, fromTop: 385) // empty space next to "Now"
        #expect(model.mode == .list)
        #expect(model.clockText(WallTime(model.shown, in: model.home.zone)) == "3:07 pm")
    }

    @Test func clickOutsideDropsABadTime() async throws {
        defer { panel.close() }
        try await startTyping("29:00")
        try await click(x: 60, fromTop: 385)
        #expect(model.mode == .list)
        #expect(!model.isPlanning)
    }

    @Test func clickInsideKeepsTyping() async throws {
        defer { panel.close() }
        try await startTyping("3:07 pm")
        try await click(x: 270, fromTop: 44)
        #expect(model.mode == .editTime(model.home.id))
    }

    /// The digits, the gap before "am", above, below, and the right edge.
    @Test(arguments: [(220, 44), (282, 34), (270, 20), (270, 70), (304, 44)] as [(CGFloat, CGFloat)])
    func firstClickShowsACursor(x: CGFloat, fromTop: CGFloat) async throws {
        defer { panel.close() }
        #expect(!(panel.firstResponder is NSTextView))
        try await click(x: x, fromTop: fromTop)
        #expect(model.mode == .editTime(model.home.id))
        let editor = try #require(panel.firstResponder as? NSTextView)
        #expect(!editor.string.isEmpty)
        #expect(editor.selectedRange().length == 0)
    }

    /// Places are rows of 44 points under the box with your own time.
    @Test(arguments: [0, 3]) func anyPlaceCanBeEdited(row: Int) async throws {
        defer { panel.close() }
        let place = model.rows[row]
        try await click(x: 275, fromTop: 110 + CGFloat(row) * 44)
        #expect(model.mode == .editTime(place.id))
        let editor = try #require(panel.firstResponder as? NSTextView)
        #expect(editor.string == model.clockText(WallTime(model.shown, in: place.zone)))
        for key in ["3", ":", "0", "7", "p", "m"] { editor.insertText(key, replacementRange: editor.selectedRange()) }
        try await settle()
        try await click(x: 60, fromTop: 385)
        #expect(model.mode == .list)
        #expect(model.clockText(WallTime(model.shown, in: place.zone)) == "3:07 pm")
    }

    @Test func clickOnAnotherTimeMovesTheTyping() async throws {
        defer { panel.close() }
        try await startTyping("3:07 pm")
        try await click(x: 275, fromTop: 110)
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
        try await click(x: 270, fromTop: 44)
        let editor = try #require(panel.firstResponder as? NSTextView)
        for key in ["5", ":", "0", "7", "p"] {
            editor.insertText(key, replacementRange: editor.selectedRange())
            try await settle()
        }
        #expect(editor.string == "5:07p")
        #expect(model.clockText(WallTime(model.shown, in: model.home.zone)) == "5:07 pm")
    }
}
