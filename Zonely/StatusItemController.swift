import SwiftUI

/// Owns the menu bar item, the panel and the clock.
/// `MenuBarExtra` cannot open from a keyboard shortcut or show pure glass, so this uses AppKit directly.
final class StatusItemController: NSObject {
    private static let reopenDelay: TimeInterval = 0.25

    private let model: AppModel
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let panel = GlassPanel()
    private var clock: Timer?
    private var clickMonitor: Any?
    private var closedAt = Date.distantPast
    private lazy var shortcuts = ShortcutListener { [weak self] in self?.toggle() }

    init(model: AppModel) {
        self.model = model
        super.init()
        setUpStatusItem()
        setUpPanel()
        startClock()
        applySettings()
    }

    private func setUpStatusItem() {
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggle)
        statusItem.button?.setAccessibilityLabel("Zonely")
    }

    private func setUpPanel() {
        let host = NSHostingView(rootView: PanelWindowView(model: model) { [panel] size in panel.glassSize = size })
        host.sizingOptions = [] // the window decides its own size
        panel.contentView = host
        panel.onClickOutside = { [weak self] in self?.close() }
        panel.onKey = { [weak self] key in self?.handle(key) ?? false }
        // In search, a click on a result must not take the typing away.
        panel.endsTypingOnClick = { [model] in model.mode != .find }
        NotificationCenter.default.addObserver(self, selector: #selector(close), name: NSWindow.didResignKeyNotification, object: panel)
    }

    /// Runs again each time a setting or a favourite time changes.
    private func applySettings() {
        withObservationTracking {
            let times = model.menuBarTimes
            statusItem.button?.attributedTitle = MenuBarTitle.text(for: times)
            statusItem.button?.image = times.isEmpty ? .timeline : nil // the flags are enough to find the app
            NSApp.appearance = model.theme.appearance
            shortcuts.listen(for: model.shortcut)
        } onChange: { [weak self] in
            Task { @MainActor in self?.applySettings() }
        }
    }

    // MARK: Clock

    private func startClock() {
        let nextMinute = Date().flooredToMinute + 60
        let timer = Timer(fireAt: nextMinute, interval: 60, target: self, selector: #selector(refresh), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(restartClock), name: NSWorkspace.didWakeNotification, object: nil)
        for name in [NSNotification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(self, selector: #selector(restartClock), name: name, object: nil)
        }
    }

    @objc private func refresh() {
        model.tick()
    }

    @objc private func restartClock() {
        NSTimeZone.resetSystemTimeZone()
        model.updateHome(zone: .current)
        clock?.fireDate = Date().flooredToMinute + 60
        model.tick()
    }

    // MARK: Panel

    @objc private func toggle() {
        if panel.isVisible { return close() }
        // A click on the icon first closes the panel (it loses focus). Do not open it again for that same click.
        guard Date().timeIntervalSince(closedAt) > Self.reopenDelay else { return }
        open()
    }

    private func open() {
        model.tick()
        placePanel()
        panel.contentView?.layoutSubtreeIfNeeded()
        panel.makeKeyAndOrderFront(nil)
        statusItem.button?.highlight(true)
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    @objc private func close() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        statusItem.button?.highlight(false)
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
        closedAt = Date()
        model.panelDidClose()
    }

    /// Puts the glass under the menu bar item, with its sides on the screen.
    /// The window reaches to the bottom of the screen and never changes size while it is open.
    private func placePanel() {
        guard let button = statusItem.button, let window = button.window, let screen = window.screen ?? .main else { return }
        let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        let limits = screen.visibleFrame.insetBy(dx: 8, dy: 0)
        let glassX = min(max(anchor.midX - Layout.width / 2, limits.minX), limits.maxX - Layout.width)
        let space = Layout.shadowSpace
        panel.setFrame(NSRect(
            x: glassX - space.left, y: limits.minY,
            width: space.left + Layout.width + space.right, height: anchor.minY - limits.minY
        ), display: true)
    }

    private func handle(_ key: GlassPanel.Key) -> Bool {
        switch key {
        case .left where model.mode == .list: model.step(forward: false)
        case .right where model.mode == .list: model.step(forward: true)
        case .escape where model.isEditingHours: withAnimation(.panel) { model.isEditingHours = false }
        case .escape where model.mode == .list: close()
        case .escape: model.mode = .list
        case .find: model.mode = .find
        case .quit: NSApp.terminate(nil)
        default: return false
        }
        return true
    }
}

/// A clear window. The SwiftUI view inside draws the glass.
final class GlassPanel: NSPanel {
    enum Key { case left, right, escape, find, quit }

    var onKey: (Key) -> Bool = { _ in false }
    /// When true, a click outside the active text box ends the typing.
    var endsTypingOnClick: () -> Bool = { true }
    var onClickOutside: () -> Void = {}
    /// The size of the glass. The rest of the window is clear.
    var glassSize = CGSize.zero

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false // the glass draws its own. The one of the window does not follow the glass while it moves.
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        animationBehavior = .utilityWindow
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { true }

    private var glassFrame: NSRect {
        NSRect(
            x: (frame.width - glassSize.width) / 2, y: frame.height - Layout.shadowSpace.top - glassSize.height,
            width: glassSize.width, height: glassSize.height
        )
    }

    override func sendEvent(_ event: NSEvent) {
        if [.leftMouseDown, .rightMouseDown].contains(event.type), !glassFrame.contains(event.locationInWindow) {
            return onClickOutside()
        }
        if event.type == .leftMouseDown, endsTypingOnClick(), isOutsideTextBox(event.locationInWindow) {
            makeFirstResponder(nil)
        }
        super.sendEvent(event)
    }

    private func isOutsideTextBox(_ point: NSPoint) -> Bool {
        let boxPadding: CGFloat = 14
        guard let editor = firstResponder as? NSTextView else { return false }
        return !editor.convert(editor.visibleRect, to: nil).insetBy(dx: -boxPadding, dy: -boxPadding).contains(point)
    }

    override func keyDown(with event: NSEvent) {
        let key: Key? = switch event.specialKey {
        case .leftArrow: .left
        case .rightArrow: .right
        default: event.charactersIgnoringModifiers == "\u{1B}" ? .escape : nil
        }
        if let key, onKey(key) { return }
        super.keyDown(with: event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command else {
            return super.performKeyEquivalent(with: event)
        }
        switch event.charactersIgnoringModifiers {
        case "n": return onKey(.find)
        case "q": return onKey(.quit)
        default: return super.performKeyEquivalent(with: event)
        }
    }
}

extension NSImage {
    /// Three day bars that start at different times, with a line for now.
    static let timeline: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            let bars: [(x: CGFloat, y: CGFloat, width: CGFloat)] = [(2, 3, 7.5), (8.5, 7.7, 8), (3, 12.4, 8)]
            NSColor.black.setFill()
            for bar in bars {
                NSBezierPath(roundedRect: NSRect(x: bar.x, y: bar.y, width: bar.width, height: 2.6), xRadius: 1.3, yRadius: 1.3).fill()
            }
            for y in [1, 11.8] as [CGFloat] {
                NSBezierPath(roundedRect: NSRect(x: 12, y: y, width: 1.5, height: 5.2), xRadius: 0.75, yRadius: 0.75).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }()
}
