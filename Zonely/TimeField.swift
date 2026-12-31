import SwiftUI

/// The time of one place. It is always a real text box, so the first click shows the cursor.
/// All places follow while you type.
struct EditableTime: View {
    /// The space between the text and the box, the same on both sides.
    private static let boxGap: CGFloat = 8

    let model: AppModel
    let place: Place
    let size: CGFloat
    /// Free space around the digits that also starts the typing.
    let clickMargin: CGFloat
    @State private var isValid = true
    /// From the first digit you see to the right end of the text.
    @State private var textWidth: CGFloat = 0

    var body: some View {
        let isEditing = model.mode == .editTime(place.id)
        TimeField(model: model, place: place, size: size, isValid: $isValid, textWidth: $textWidth)
            .fixedSize()
            .background(alignment: .trailing) {
                if isEditing {
                    RoundedRectangle(cornerRadius: 9).fill(.background.opacity(0.7))
                        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(isValid ? Color.primary : .orange, lineWidth: 1.5) }
                        .frame(width: textWidth + 2 * Self.boxGap)
                        .padding(.trailing, TimeTextField.textInset - Self.boxGap)
                        .padding(.vertical, -2)
                }
            }
            .padding(.vertical, clickMargin)
            .padding(.horizontal, Layout.inset)
            .contentShape(.rect)
            .onTapGesture { model.mode = .editTime(place.id) }
            .padding(.horizontal, -Layout.inset)
            .padding(.vertical, -clickMargin)
    }
}

private struct TimeField: NSViewRepresentable {
    let model: AppModel
    let place: Place
    let size: CGFloat
    @Binding var isValid: Bool
    @Binding var textWidth: CGFloat

    private var digitFont: NSFont { .monospacedDigitSystemFont(ofSize: size, weight: .semibold) }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> TimeTextField {
        let field = TimeTextField()
        field.font = digitFont // single-line boxes place the text by this font
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.allowsEditingTextAttributes = true // keeps am and pm small while you type
        field.cell?.isScrollable = true
        field.cell?.usesSingleLineMode = true
        field.toolTip = "Click to type a time"
        field.delegate = context.coordinator
        field.onFocus = { [weak coordinator = context.coordinator] in coordinator?.begin() }
        field.replacesAll = { [weak coordinator = context.coordinator] in coordinator?.replacesAll(with: $0) ?? false }
        return field
    }

    func updateNSView(_ field: TimeTextField, context: Context) {
        let coordinator = context.coordinator
        coordinator.view = self
        coordinator.field = field
        field.setAccessibilityLabel("Time in \(place.name)")
        let shouldEdit = model.mode == .editTime(place.id)
        if !coordinator.isEditing { coordinator.show(coordinator.shownText) }
        guard shouldEdit != coordinator.isEditing else { return }
        // The focus cannot change while SwiftUI updates its views.
        Task { coordinator.matchFocusToMode() }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView field: TimeTextField, context: Context) -> CGSize? {
        let text = field.attributedStringValue.size()
        let cellPadding = TimeTextField.textInset * 3
        return CGSize(width: max(text.width.rounded(.up) + cellPadding, size * 4.4), height: field.intrinsicContentSize.height)
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var view: TimeField
        weak var field: TimeTextField?
        private(set) var isEditing = false
        private var plannedBefore: Date?
        /// True until the first change. The first digit then replaces the whole old time.
        private var isUntouched = true

        init(_ view: TimeField) { self.view = view }

        private var model: AppModel { view.model }
        private var editMode: AppModel.Mode { .editTime(view.place.id) }
        var shownText: String { model.clockText(WallTime(model.shown, in: view.place.zone)) }

        private var typedDate: Date? {
            guard let text = field?.currentEditor()?.string else { return nil }
            // The arrow keys can go back in time. Typed text always means the next such time.
            if text == shownText { return model.shown.flooredToMinute }
            return TypedTime.next(text, after: model.now, in: view.place.zone, is24Hour: model.is24Hour)
        }

        // MARK: Start and end

        func begin() {
            guard !isEditing else { return }
            isEditing = true
            isUntouched = true
            plannedBefore = model.planned
            view.isValid = true
            view.textWidth = visibleWidth(of: styled(shownText))
            model.mode = editMode
        }

        func matchFocusToMode() {
            guard let field, let window = field.window, (model.mode == editMode) != isEditing else { return }
            if isEditing { window.makeFirstResponder(nil) } else { window.makeFirstResponder(field) }
        }

        private func finish(isKept: Bool) {
            guard isEditing else { return }
            isEditing = false
            if model.mode == editMode {
                if !isKept { model.plan(for: plannedBefore) }
                model.mode = .list
            }
            show(shownText)
        }

        // MARK: Typing

        func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
            switch command {
            case #selector(NSResponder.insertNewline): if typedDate != nil { end(isKept: true) }
            case #selector(NSResponder.cancelOperation): end(isKept: false)
            case #selector(NSResponder.moveUp): nudge(minutes: 1, in: textView)
            case #selector(NSResponder.moveDown): nudge(minutes: -1, in: textView)
            default: return false
            }
            return true
        }

        private func end(isKept: Bool) {
            finish(isKept: isKept)
            field?.window?.makeFirstResponder(nil)
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let editor = field?.currentEditor() as? NSTextView else { return }
            style(editor)
            let date = typedDate
            view.isValid = date != nil
            model.plan(for: date ?? plannedBefore)
        }

        func controlTextDidEndEditing(_ notification: Notification) {
            finish(isKept: typedDate != nil)
        }

        private func nudge(minutes: Double, in editor: NSTextView) {
            model.plan(for: model.shown.flooredToMinute + minutes * 60)
            editor.string = shownText
            style(editor)
            isUntouched = true
            view.isValid = true
        }

        /// A full time is already there, so one more digit can only mean a new time.
        func replacesAll(with text: String) -> Bool {
            defer { isUntouched = false }
            return isUntouched && text.first?.isNumber == true
        }

        // MARK: Look

        func show(_ text: String) {
            guard let field, field.stringValue != text else { return }
            field.attributedStringValue = styled(text)
        }

        private func style(_ editor: NSTextView) {
            guard let storage = editor.textStorage else { return }
            let selection = editor.selectedRange()
            storage.setAttributedString(styled(editor.string))
            editor.setSelectedRange(selection)
            // The box can grow while you type, but it does not jump smaller.
            view.textWidth = max(view.textWidth, visibleWidth(of: storage))
        }

        /// Without the empty space that a digit like 1 has on its left.
        private func visibleWidth(of text: NSAttributedString) -> CGFloat {
            text.size().width - max(0, text.boundingRect(with: .zero, options: .usesDeviceMetrics).minX)
        }

        /// Big digits, small am and pm.
        private func styled(_ text: String) -> NSAttributedString {
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .right
            paragraph.lineBreakMode = .byClipping
            let result = NSMutableAttributedString(string: text, attributes: [
                .font: view.digitFont,
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: paragraph,
            ])
            if let letters = text.range(of: "\\s*[A-Za-z]+\\s*$", options: .regularExpression) {
                let small = NSFont.systemFont(ofSize: max(12, view.size * 0.44), weight: .medium)
                result.addAttribute(.font, value: small, range: NSRange(letters, in: text))
            }
            return result
        }
    }
}

/// Tells when the typing starts, and lets the first digit replace the whole text.
private final class TimeTextField: NSTextField, NSTextViewDelegate {
    /// The space that macOS leaves on each side of the text.
    static let textInset: CGFloat = 2

    var onFocus: () -> Void = {}
    var replacesAll: (String) -> Bool = { _ in false }

    /// Without this, macOS starts the typing by itself each time the panel opens.
    override var canBecomeKeyView: Bool { false }

    override func becomeFirstResponder() -> Bool {
        let isFocused = super.becomeFirstResponder()
        if isFocused {
            // macOS selects all the text here. Show a cursor at the end instead. A click moves it after this.
            currentEditor()?.selectedRange = NSRange(location: stringValue.utf16.count, length: 0)
            onFocus()
        }
        return isFocused
    }

    func textView(_ textView: NSTextView, shouldChangeTextIn range: NSRange, replacementString text: String?) -> Bool {
        guard let text, replacesAll(text) else { return true }
        textView.insertText(text, replacementRange: NSRange(location: 0, length: textView.string.utf16.count))
        return false
    }

    /// The right-click menu of the place, not the one for text.
    override func rightMouseDown(with event: NSEvent) {
        if currentEditor() == nil { nextResponder?.rightMouseDown(with: event) } else { super.rightMouseDown(with: event) }
    }
}
