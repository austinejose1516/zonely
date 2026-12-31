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
        #expect(model.mode == .editTime)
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
        #expect(model.mode == .editTime)
    }

    /// The digits, the gap before "am", above, below, and the right edge.
    @Test(arguments: [(220, 44), (282, 34), (270, 18), (270, 72), (304, 44)] as [(CGFloat, CGFloat)])
    func firstClickShowsACursor(x: CGFloat, fromTop: CGFloat) async throws {
        defer { panel.close() }
        try await click(x: x, fromTop: fromTop)
        #expect(model.mode == .editTime)
        let editor = try #require(panel.firstResponder as? NSTextView)
        #expect(!editor.string.isEmpty)
        #expect(editor.selectedRange() == NSRange(location: editor.string.utf16.count, length: 0))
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
