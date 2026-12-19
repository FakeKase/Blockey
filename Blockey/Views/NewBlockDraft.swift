import Foundation

/// The New block page's state that is not a value being edited: which picker row is open, whether
/// the keyboard is up, and whether Add is allowed (`docs/ui-spec-new-block.md` 1.3, 1.4, 3.3).
/// Foundation only, so the rules are tested and the view only reads them.
struct NewBlockDraft: Equatable {

    enum Panel: Equatable { case length, start }

    static let addLabel = "Add block"
    /// The spoken hint on a disabled Add (sighted people have the empty, focused field).
    static let titleHint = "Type a title first"

    var title = ""
    /// The row whose panel is showing. Only one at a time.
    private(set) var openPanel: Panel?
    private(set) var isKeyboardUp = false
    /// Set once written, so a second tap during the dismiss cannot add a second block.
    private(set) var isDone = false

    // MARK: Rows and keyboard

    /// Tapping a row: opens it, closing the other; tapping the open row closes it. Opening
    /// dismisses the keyboard (a keyboard and a 160 pt panel cannot share the screen); closing
    /// does not bring it back.
    mutating func toggle(_ panel: Panel) {
        if openPanel == panel {
            openPanel = nil
        } else {
            openPanel = panel
            isKeyboardUp = false
        }
    }

    /// Tapping the title field closes any open panel for the same reason.
    mutating func focusTitle() {
        openPanel = nil
        isKeyboardUp = true
    }

    mutating func dismissKeyboard() { isKeyboardUp = false }

    /// The summary line is hidden while the keyboard covers it (the overlap is still enforced).
    var showsSummary: Bool { !isKeyboardUp }

    /// Between the page's sections: tighter with the keyboard up (mock: 16, otherwise 24).
    var gap: CGFloat { isKeyboardUp ? Spacing.md : Spacing.lg }

    // MARK: Title

    /// What a title field edit becomes. `axis: .vertical` makes Return insert a newline, so a
    /// typed `\n` is read as Done: it is stripped and the keyboard closes. Return **does not
    /// add** (owner decision Q4); the page has settings the person may want to see first.
    struct TitleEdit: Equatable {
        var text: String
        var returnPressed: Bool
    }

    /// Typing is left alone (IME composition, a trailing space mid-word), as in
    /// `BlockComposerFields`: only past 200 characters is the text cut, by `Character`, so a Thai
    /// cluster is never split. A newline (Return, or a multi line paste) is rewritten through
    /// `ComposerTitle.forSubmit` and closes the keyboard.
    static func titleAfterEdit(_ raw: String) -> TitleEdit {
        if raw.contains(where: \.isNewline) {
            return TitleEdit(text: ComposerTitle.forSubmit(raw), returnPressed: true)
        }
        if raw.count > ComposerTitle.maxLength {
            return TitleEdit(text: String(raw.prefix(ComposerTitle.maxLength)), returnPressed: false)
        }
        return TitleEdit(text: raw, returnPressed: false)
    }

    mutating func apply(_ edit: TitleEdit) {
        title = edit.text
        if edit.returnPressed { dismissKeyboard() }
    }

    // MARK: Add

    var hasTitle: Bool { !ComposerTitle.forSubmit(title).isEmpty }
    var canAdd: Bool { hasTitle && !isDone }
    /// Nil once there is a title, or once written (Add is then off for another reason).
    var addHint: String? { hasTitle ? nil : Self.titleHint }

    mutating func markDone() { isDone = true }
}
