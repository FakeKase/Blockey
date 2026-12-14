import Foundation

/// The words on the "Plan <day>" sheet that depend on counts, kept as pure functions so the
/// views only lay them out and the sentences can be tested. Foundation only, like the rest of
/// `Planning/`.
enum PlanCopy {

    private static func plural(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }

    /// "on Monday", but plain "today" and "tomorrow", which read badly after "on".
    static func on(_ dayPhrase: String) -> String {
        dayPhrase == "today" || dayPhrase == "tomorrow" ? dayPhrase : "on \(dayPhrase)"
    }

    /// Said wherever blocks are about to be deleted. A block with no token cannot be traced back
    /// to a task, so it cannot be put back in the inbox.
    static func untaggedLoss(count: Int) -> String {
        count == 1
            ? "One block has lost its Blockey tag, so it cannot be returned to the inbox. It will be deleted for good."
            : "\(count) blocks have lost their Blockey tag, so they cannot be returned to the inbox. They will be deleted for good."
    }

    /// "3 blocks · 1 moved to fit · 1 to your inbox"
    static func countLine(for preview: StampPreview) -> String {
        var parts = [plural(preview.confirmCount, "block")]
        let moved = preview.rows.filter { if case .moved = $0.kind { return true } else { return false } }.count
        if moved > 0 { parts.append("\(moved) moved to fit") }
        if preview.inboxCount > 0 { parts.append("\(preview.inboxCount) to your inbox") }
        return parts.joined(separator: " \u{00B7} ")
    }

    /// The confirm button. `deleting` is how many blocks Start over removes, 0 in Keep.
    static func confirmTitle(for preview: StampPreview, deleting: Int, dayPhrase: String) -> String {
        if preview.isConfirmDisabled { return "Nothing fits" }
        if preview.mode == .startOver {
            return "Delete \(deleting) and add \(plural(preview.confirmCount, "block"))"
        }
        return "Add \(plural(preview.confirmCount, "block")) for \(dayPhrase)"
    }

    /// What Start over warns about, as separate sentences so the view can lay them out.
    ///
    /// `deleting` counts the editable own blocks the clear removes. `untagged` is the subset
    /// with no token. `kept` is the own blocks the clear leaves alone (repeating or multi-day).
    static func startOverWarnings(deleting: Int, untagged: Int, kept: Int, dayPhrase: String) -> [String] {
        var lines = [
            "Deletes \(plural(deleting, "block")) \(on(dayPhrase)), including any you placed by hand. "
                + "Blocks that came from your inbox go back to your inbox. Your meetings are not touched."
        ]
        if untagged > 0 { lines.append(untaggedLoss(count: untagged)) }
        if kept > 0 {
            lines.append(kept == 1
                         ? "1 repeating or multi-day block stays where it is."
                         : "\(kept) repeating or multi-day blocks stay where they are.")
        }
        return lines
    }

    /// Under a disabled confirm button.
    static func nothingFits(isToday: Bool) -> String {
        isToday ? "Your day is full from now on. Try tomorrow." : "Your meetings fill this day. Nothing fits."
    }

    static func zeroLength(count: Int) -> String {
        count == 1 ? "1 row has no length and was skipped." : "\(count) rows have no length and were skipped."
    }

    /// The inbox row's note for a task that fell out of a template.
    static func inboxNote(templateName: String?) -> String {
        "from \(templateName ?? "your template"), no room"
    }

    /// The Place-all button, and its reason when disabled.
    ///
    /// `fitting` is how many of the `count` open tasks fit on their own. When only some do, the
    /// button says so rather than promising all of them.
    static func placeAllTitle(count: Int, fitting: Int? = nil, dayPhrase: String) -> String {
        if let fitting, fitting > 0, fitting < count { return "Place what fits for \(dayPhrase)" }
        return count == 1 ? "Place 1 for \(dayPhrase)" : "Place all \(count) for \(dayPhrase)"
    }

    static func placeAllReason(isToday: Bool, dayPhrase: String) -> String {
        isToday ? "Nothing fits in the time you have left." : "Nothing fits \(on(dayPhrase))."
    }

    // MARK: New block (Today-first UI spec, section 5)

    /// A clock time the way every New block string shows it ("2:30 PM"). One place, so the
    /// button, the banner and the conflict line cannot disagree.
    static func timeText(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    /// Above the bottom bar when no 15 minute gap is left. `dayPhrase` is "today", "tomorrow" or
    /// a weekday name, as everywhere else in this file.
    static func noFreeTime(dayPhrase: String) -> String {
        dayPhrase == "today" ? "No free time left today." : "No free time \(on(dayPhrase))."
    }

    /// The bar on a day that has passed.
    static let dayHasPassed = "This day has passed."

    /// Said when a plan was confirmed for a day that ended while the sheet was open (opened at
    /// 23:58, confirmed after midnight). Nothing was written or deleted.
    static let planDayHasPassed = "This day has passed, so nothing was added or changed."

    /// The success banner: `Added “Gym” at 2:30 PM`, or `Added “Gym” for Thursday at 2:30 PM`
    /// off today. The title is shown as stored (already trimmed by the composer).
    static func added(title: String, start: Date, dayPhrase: String) -> String {
        let quoted = "\u{201C}\(title)\u{201D}"
        let when = dayPhrase == "today" ? "at \(timeText(start))" : "for \(dayPhrase) at \(timeText(start))"
        return "Added \(quoted) \(when)"
    }

    /// Inline in the sheet when a meeting arrived while the user typed. With a later fit the
    /// button then offers that time; without one the button is disabled.
    static func conflict(nextFit: Date?, dayPhrase: String) -> String {
        if let nextFit {
            return "That time is no longer free. The next free time is \(timeText(nextFit))."
        }
        return "That time is no longer free, and nothing else fits \(on(dayPhrase))."
    }

    /// The sheet's primary button.
    static func addBlockButton(start: Date) -> String { "Add block at \(timeText(start))" }

    /// Shown when some length chip is disabled. `minutes` is what is free there.
    static func fitNote(availableMinutes minutes: Int) -> String {
        "Only \(SuggestionChipText.duration(minutes)) free here."
    }

    /// Shown once, in place of the fit note, after a suggestion's length was cut to the free time.
    static func shortened(to minutes: Int) -> String {
        "Shortened to \(SuggestionChipText.duration(minutes)) to fit the free time."
    }

    /// The chip that restores the last block's category and length: `Same as last: Focus, 1h`.
    static func sameAsLast(categoryName: String, minutes: Int) -> String {
        "Same as last: \(categoryName), \(SuggestionChipText.duration(minutes))"
    }

    /// The warning banner for a tap that did not open the sheet. Nil for a tap on a meeting or a
    /// block: that is silent, no banner and no haptic.
    static func tapWarning(for rejection: DaySchedule.TapRejection) -> String? {
        switch rejection {
        case .busy: nil
        case .tooShort: "That gap is under 15 minutes. Tap a longer one."
        case .passed: "That time has passed. Tap a later time."
        case .outsideHours: "That is outside your planning hours. You can change them in Settings."
        }
    }
}
