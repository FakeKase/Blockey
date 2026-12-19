import Testing
import Foundation
@testable import Blockey

/// The New block page's pure state: which picker row is open, whether the keyboard is up, and
/// when Add is allowed (docs/ui-spec-new-block.md, 1.3, 1.4 and 3.3).
@Suite("New block draft")
struct NewBlockDraftTests {

    // MARK: Rows

    @Test("Both rows start closed")
    func startsClosed() {
        #expect(NewBlockDraft().openPanel == nil)
    }

    @Test("Tapping a row opens it, tapping it again closes it")
    func toggle() {
        var d = NewBlockDraft()
        d.toggle(.length)
        #expect(d.openPanel == .length)
        d.toggle(.length)
        #expect(d.openPanel == nil)
    }

    @Test("Only one row is open: opening the other closes the first")
    func oneAtATime() {
        var d = NewBlockDraft()
        d.toggle(.length)
        d.toggle(.start)
        #expect(d.openPanel == .start)
        d.toggle(.length)
        #expect(d.openPanel == .length)
    }

    @Test("Opening a row dismisses the keyboard; closing one does not bring it back")
    func keyboard() {
        var d = NewBlockDraft()
        d.focusTitle()
        #expect(d.isKeyboardUp)
        d.toggle(.start)
        #expect(!d.isKeyboardUp)
        d.toggle(.start)
        #expect(!d.isKeyboardUp)
    }

    @Test("Focusing the title closes an open row")
    func titleClosesRow() {
        var d = NewBlockDraft()
        d.toggle(.length)
        d.focusTitle()
        #expect(d.openPanel == nil)
        #expect(d.isKeyboardUp)
    }

    @Test("The summary is hidden while the keyboard is up and gaps tighten")
    func layout() {
        var d = NewBlockDraft()
        #expect(d.showsSummary)
        #expect(d.gap == Spacing.lg)
        d.focusTitle()
        #expect(!d.showsSummary)
        #expect(d.gap == Spacing.md)
    }

    // MARK: Return

    @Test("Return only closes the keyboard: it is stripped from the title and never adds")
    func returnKey() {
        var d = NewBlockDraft()
        d.focusTitle()
        d.title = "Gym"
        let edit = NewBlockDraft.titleAfterEdit("Gym\n")
        #expect(edit.text == "Gym")
        #expect(edit.returnPressed)
        d.apply(edit)
        #expect(!d.isKeyboardUp)
        #expect(!d.isDone)
        #expect(d.title == "Gym")
        let plain = NewBlockDraft.titleAfterEdit("Gym 2")
        #expect(plain.text == "Gym 2")
        #expect(!plain.returnPressed)
    }

    @Test("A pasted multi line title keeps its words as one line")
    func pasted() {
        let edit = NewBlockDraft.titleAfterEdit("Read\nchapter")
        #expect(edit.returnPressed)
        #expect(edit.text == "Read chapter")
    }

    @Test("Typing is left alone: a trailing space survives, only the cap rewrites")
    func typingUntouched() {
        #expect(NewBlockDraft.titleAfterEdit("Gym ").text == "Gym ")
        #expect(NewBlockDraft.titleAfterEdit("  ").text == "  ")
    }

    @Test("The title is capped at 200 characters")
    func cap() {
        let long = String(repeating: "a", count: 300)
        #expect(NewBlockDraft.titleAfterEdit(long).text.count == 200)
    }

    // MARK: Add

    @Test("An empty or blank title keeps Add off and says why")
    func emptyTitle() {
        var d = NewBlockDraft()
        #expect(!d.canAdd)
        #expect(d.addHint == "Type a title first")
        d.title = "   \n "
        #expect(!d.canAdd)
        #expect(d.addHint == "Type a title first")
        d.title = "Gym"
        #expect(d.canAdd)
        #expect(d.addHint == nil)
    }

    @Test("Once written, a second tap cannot add again")
    func writing() {
        var d = NewBlockDraft()
        d.title = "Gym"
        d.markDone()
        #expect(!d.canAdd)
        #expect(d.addHint == nil)
    }

    @Test("The button reads Add block, with no time in it")
    func label() {
        #expect(NewBlockDraft.addLabel == "Add block")
        #expect(NewBlockDraft.titleHint == "Type a title first")
    }
}
