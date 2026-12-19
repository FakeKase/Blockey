import Foundation

/// Every string VoiceOver speaks on the timeline (`docs/ui-spec-timeline-accessibility.md`
/// sections 3, 4 and 5.4). Foundation only, so the strings are tested and the chips, the free
/// slots and the rotor's announcements cannot drift apart.
///
/// Times are built by formatters from the `calendar` and `locale` passed in, never hard-coded:
/// the owner's Mac is Buddhist, and a phone may be on a 12 or a 24 hour clock. The words around
/// them are English literals like every other string in the app (there is no String Catalog).
enum TimelineSpeech {

    // MARK: Times

    /// "9:30 to 10 AM", "2 to 3 PM", "11:30 AM to 12:30 PM", or "09:30 to 10:00" on a 24 hour clock.
    ///
    /// On a 12 hour clock the first end drops its AM or PM when both ends fall in the same half
    /// of the day, and whole hours drop their minutes. On a 24 hour clock the minutes always
    /// stay: a spoken "10" would be ambiguous.
    static func range(_ range: TimeRange, calendar: Calendar, locale: Locale) -> String {
        let twelve = uses12Hour(locale)
        let formatter = makeFormatter(calendar: calendar, locale: locale)
        var first = string(range.start, twelve: twelve, formatter: formatter, calendar: calendar)
        let last = string(range.end, twelve: twelve, formatter: formatter, calendar: calendar)
        if twelve, sameHalf(range.start, range.end, calendar: calendar) {
            // Strip the first end's period symbol and the space beside it.
            for symbol in [formatter.amSymbol, formatter.pmSymbol].compactMap({ $0 }) where !symbol.isEmpty {
                first = first.replacingOccurrences(of: symbol, with: "")
            }
            first = first.trimmingCharacters(in: spaceLike)
        }
        return "\(first) to \(last)"
    }

    /// One time: "2:41 PM", "2 PM", or "14:41". The same rule as `range`, without the elision.
    static func time(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        string(date, twelve: uses12Hour(locale),
               formatter: makeFormatter(calendar: calendar, locale: locale), calendar: calendar)
    }

    private static let spaceLike = CharacterSet.whitespacesAndNewlines
        .union(CharacterSet(charactersIn: "\u{202F}\u{00A0}"))

    /// The same test `NowPillText` uses: a locale's hour template has an "a" when it is 12 hour.
    private static func uses12Hour(_ locale: Locale) -> Bool {
        (DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale) ?? "").contains("a")
    }

    private static func makeFormatter(calendar: Calendar, locale: Locale) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        return formatter
    }

    private static func string(_ date: Date, twelve: Bool, formatter: DateFormatter, calendar: Calendar) -> String {
        let minute = calendar.component(.minute, from: date)
        formatter.setLocalizedDateFormatFromTemplate(twelve && minute == 0 ? "j" : "jm")
        // iOS 17 puts U+202F before AM and PM. Speech is unaffected; plain spaces keep strings comparable.
        return formatter.string(from: date)
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .trimmingCharacters(in: spaceLike)
    }

    private static func sameHalf(_ a: Date, _ b: Date, calendar: Calendar) -> Bool {
        (calendar.component(.hour, from: a) < 12) == (calendar.component(.hour, from: b) < 12)
    }

    // MARK: Titles

    /// An event with no name (`Block.init(event:)` writes "(no title)") reads as "Untitled".
    private static func spokenTitle(_ title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed == "(no title)" ? "Untitled" : trimmed
    }

    // MARK: Meetings and blocks

    static func meetingLabel(title: String) -> String { "\(spokenTitle(title)), meeting" }

    /// "Not movable" lives in the value so the whole reads title, kind, time, then the lock.
    static func meetingValue(range span: TimeRange, calendar: Calendar, locale: Locale) -> String {
        "\(range(span, calendar: calendar, locale: locale)), not movable"
    }

    /// "{title}, {category} block", or "{category} block" when the title is the category name
    /// (case-insensitive), so a default block is not read twice.
    static func blockLabel(title: String, categoryTitle: String, isDone: Bool) -> String {
        let name = spokenTitle(title)
        let category = categoryTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = name.compare(category, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            ? "\(category) block"
            : "\(name), \(category) block"
        return isDone ? "\(base), done" : base
    }

    static func blockValue(range span: TimeRange, overlaps: [OverlapCopy.Meeting], isEditable: Bool,
                           calendar: Calendar, locale: Locale) -> String {
        range(span, calendar: calendar, locale: locale)
            + OverlapCopy.spokenSuffix(overlaps)
            + (isEditable ? "" : ", not movable")
    }

    // MARK: Header and all-day

    /// The day header's summary for VoiceOver: " · " becomes ", " and the shorthand is spelled out
    /// ("4h free" reads as "4 h", "45 min free" as "min").
    static func spokenSummary(_ visual: String) -> String {
        var text = visual.replacingOccurrences(of: " · ", with: ", ")
        if let hours = text.range(of: #"(\d+)h free"#, options: .regularExpression) {
            let match = String(text[hours])
            let count = Int(match.prefix { $0.isNumber }) ?? 0
            text.replaceSubrange(hours, with: "\(count) \(count == 1 ? "hour" : "hours") free")
        }
        if let minutes = text.range(of: #"(\d+) min free"#, options: .regularExpression) {
            let match = String(text[minutes])
            let count = Int(match.prefix { $0.isNumber }) ?? 0
            text.replaceSubrange(minutes, with: "\(count) \(count == 1 ? "minute" : "minutes") free")
        }
        return text
    }

    static let allDayLabel = "All day"

    /// "Holiday", or "Holiday and Exam week": a localised list, so the "and" follows the language.
    static func allDayValue(titles: [String]) -> String {
        ListFormatter.localizedString(byJoining: titles.map(spokenTitle))
    }

    // MARK: Free slot and now

    static func freeSlotLabel(minutes: Int) -> String { "Free slot, \(SpokenDuration.text(minutes: minutes))" }

    static func freeSlotValue(range span: TimeRange, calendar: Calendar, locale: Locale) -> String {
        range(span, calendar: calendar, locale: locale)
    }

    /// Curly quotes around the armed task's title, as the rest of the app writes them.
    static func freeSlotHint(armedTitle: String?) -> String {
        guard let armedTitle else { return "Opens the new block form" }
        return "Places \u{201C}\(armedTitle)\u{201D} here"
    }

    static let nowLabel = "Now"

    static func nowValue(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        time(date, calendar: calendar, locale: locale)
    }

    // MARK: Rotor results

    /// The rotor's action names, in the order they are offered.
    static func actionName(_ nudge: AccessibilityNudge) -> String {
        let step = ManualEdit.nudgeMinutes
        switch nudge {
        case .earlier: return "Move \(step) minutes earlier"
        case .later:   return "Move \(step) minutes later"
        case .longer:  return "Make \(step) minutes longer"
        case .shorter: return "Make \(step) minutes shorter"
        }
    }

    static func moved(to span: TimeRange, overlaps: [OverlapCopy.Meeting], calendar: Calendar, locale: Locale) -> String {
        "Moved to \(range(span, calendar: calendar, locale: locale))" + OverlapCopy.spokenSuffix(overlaps)
    }

    static func lengthChanged(to span: TimeRange, overlaps: [OverlapCopy.Meeting], calendar: Calendar, locale: Locale) -> String {
        let minutes = Int((span.duration / 60).rounded())
        return "Now \(SpokenDuration.text(minutes: minutes)), \(range(span, calendar: calendar, locale: locale))"
            + OverlapCopy.spokenSuffix(overlaps)
    }

    /// A refusal is a fact about the block, never a blame on the user. The action is named too:
    /// "end after midnight" reads differently for later and for longer.
    static func refusal(_ refusal: NudgeRefusal, for nudge: AccessibilityNudge) -> String {
        let action: String
        switch nudge {
        case .earlier: action = "move earlier"
        case .later:   action = "move later"
        case .longer:  action = "make it longer"
        case .shorter: action = "make it shorter"
        }
        let reason: String
        switch refusal {
        case .startsBeforeMidnight: reason = "It would start on the day before."
        case .endsAfterMidnight:    reason = "It would end after midnight."
        case .tooLong:              reason = "\(SpokenDuration.text(minutes: ManualEdit.sheetCeilingMinutes)) is the longest."
        case .tooShort:             reason = "\(SpokenDuration.text(minutes: ManualEdit.resizeFloorMinutes)) is the shortest."
        }
        return "Can't \(action). \(reason)"
    }

    // MARK: Reading order

    enum ReadingKind: Int {
        case meeting = 0, block = 1, freeSlot = 2, now = 3
    }

    /// VoiceOver's sort priority: larger reads first. Earlier is larger; at the same start a
    /// meeting reads before a block, then by column left to right. The now line sits at its own
    /// time. Elapsed seconds, so a 23 or 25 hour day still orders.
    static func readingPriority(start: Date, visibleStart: Date, kind: ReadingKind, column: Int) -> Double {
        let elapsed = start.timeIntervalSince(visibleStart)
        if kind == .now { return -elapsed - 0.1 }
        return -elapsed - Double(kind.rawValue) * 0.25 - Double(column) * 0.01
    }
}
