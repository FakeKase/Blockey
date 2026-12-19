import Foundation
import SwiftData

#if DEBUG && targetEnvironment(simulator)
/// Drives the app into a realistic, populated state on launch so the whole
/// screen can be reviewed without tapping through it by hand.
///
/// Simulator-and-Debug only, at compile time rather than behind a runtime flag,
/// so there is no build in which this can touch a real person's calendar.
/// Triggered with `-blockeyDemo` as a launch argument.
enum DemoScenario {

    static var isRequested: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyDemo")
    }

    /// `-blockeyNow 10:15` pins the "current time" so screenshots and reviews
    /// show a realistic working hour rather than whenever the build ran.
    static var overrideNow: Date? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-blockeyNow"), index + 1 < args.count else { return nil }
        let parts = args[index + 1].split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return Calendar.current.startOfDay(for: .now)
            .addingTimeInterval(TimeInterval(parts[0] * 3600 + parts[1] * 60))
    }

    /// Stamp the weekday's template immediately, for reviewing a planned day.
    static var shouldStamp: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyStamp")
    }

    /// `-blockeyPlanSheet` opens the "Plan <day>" sheet after any `-blockeyStamp` has landed;
    /// add `-blockeyStartOver` to open it with Start over selected (needs a stamped day).
    static var wantsPlanSheet: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyPlanSheet")
    }
    static var wantsStartOver: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyStartOver")
    }

    /// `-blockeySettings` opens the Settings sheet.
    static var wantsSettings: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeySettings")
    }

    /// `-blockeyTemplates` opens the Templates sheet, for screenshots without a tap.
    static var wantsTemplates: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyTemplates")
    }

    /// `-blockeyInbox` opens the inbox tray at its medium height.
    static var wantsInbox: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyInbox")
    }

    /// `-blockeyNewBlock` opens the New block sheet at the first free slot, as a tap on "Add a
    /// block" would, so the sheet can be screenshotted without a tap. `-blockeyDayOffset <n>`
    /// moves the day on screen by n days (-1 is yesterday), for the past-day bar.
    static var wantsNewBlock: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyNewBlock")
    }
    static var dayOffset: Int? { value(after: "-blockeyDayOffset").flatMap(Int.init) }

    /// `-blockeyComposerText <text>` pre-fills the inbox composer, so suggestions can be
    /// screenshotted without a keyboard.
    static var composerText: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-blockeyComposerText"), index + 1 < args.count else { return nil }
        return args[index + 1]
    }

    /// `-blockeyCustomCategories` seeds an active custom category, an archived one, and three
    /// blocks: one on the custom category, one on the archived one and one on a slug no
    /// definition has (a stand-in). `-blockeyManyCategories` adds two more customs, which takes
    /// the composer past its eight-chip limit. Simulator only, like everything in this file.
    static var wantsCustomCategories: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyCustomCategories")
    }
    static var wantsManyCategories: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyManyCategories")
    }

    /// `-blockeyOpenBlock <title>` opens that block's sheet; `-blockeyCategoryList` then pushes
    /// the category list from its Category row.
    static var openBlockTitle: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-blockeyOpenBlock"), index + 1 < args.count else { return nil }
        return args[index + 1]
    }
    static var wantsCategoryList: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyCategoryList")
    }

    /// `-blockeyCategories` pushes Settings, Categories (add `-blockeySettings` to open Settings
    /// first). `-blockeyCategoryEditor` opens the Add editor on top of it; `-blockeyEditorName`,
    /// `-blockeyEditorEmoji` and `-blockeyEditorColor #RRGGBB` pre-fill it, so the Other...
    /// row and its warning can be screenshotted without driving the system colour picker.
    /// `-blockeyArchiveSheet <slug>` opens the move-to sheet. `-blockeyComposerNew` opens the
    /// category editor from the composer's New chip.
    static var wantsCategories: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyCategories")
    }
    static var editorPreset: String? {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-blockeyCategoryEditor") else { return nil }
        return "add"
    }
    /// New block page, for screenshots without a tap (docs/ui-spec-new-block.md 9.1):
    /// `-blockeyNewBlockOpen length|starts` opens that panel, `-blockeyNewBlockStart HH:MM` and
    /// `-blockeyNewBlockMinutes N` force the range (13:00 lies over the seeded meeting), and
    /// `-blockeyNewBlockKeyboard off` leaves the title unfocused so the keyboard stays down.
    static var newBlockOpen: String? { value(after: "-blockeyNewBlockOpen") }
    static var newBlockMinutes: Int? { value(after: "-blockeyNewBlockMinutes").flatMap(Int.init) }
    /// Built on the shown day (so `-blockeyDayOffset` works with it), not on today.
    static func newBlockStart(on day: Date, calendar: Calendar) -> Date? {
        guard let text = value(after: "-blockeyNewBlockStart") else { return nil }
        let parts = text.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day)
    }
    /// `-blockeyNewBlockAutoAdd` taps Add for the page two seconds after it opens, so the banner,
    /// the scroll and the highlight can be screenshotted (the simulator cannot tap).
    static var newBlockAutoAdd: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyNewBlockAutoAdd")
    }
    static var newBlockKeyboardOff: Bool { value(after: "-blockeyNewBlockKeyboard") == "off" }

    private static func value(after flag: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: flag), index + 1 < args.count else { return nil }
        return args[index + 1]
    }
    static var editorName: String? { value(after: "-blockeyEditorName") }
    static var editorEmoji: String? { value(after: "-blockeyEditorEmoji") }
    static var editorColor: String? { value(after: "-blockeyEditorColor") }
    static var archiveSheetSlug: String? { value(after: "-blockeyArchiveSheet") }
    /// `-blockeyWelcome` shows the welcome slides whatever the flag and calendar access say (the
    /// scripts grant access before launch, so they would never show otherwise).
    /// `-blockeyWelcomeReplay` opens Settings' replay cover (pair it with `-blockeySettings`).
    static var wantsWelcome: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyWelcome")
    }
    /// `-blockeyWelcomePage <0-3>` starts the slides on that page, so each can be screenshotted
    /// without a tap.
    static var welcomePage: Int? { value(after: "-blockeyWelcomePage").flatMap(Int.init) }
    static var wantsWelcomeReplay: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyWelcomeReplay")
    }

    /// `-blockeyEditorAutoSave` saves the pre-filled Add editor at once, so a screenshot can show
    /// the composer after a category was created from its New chip.
    static var wantsEditorAutoSave: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyEditorAutoSave")
    }
    static var wantsComposerNew: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyComposerNew")
    }

    /// `-blockeyArm` arms the first open inbox task, so the armed-slot candidates and their
    /// "Tap to place" label can be screenshotted without a tap.
    static var wantsArmed: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyArm")
    }

    /// `-blockeyOvernight` adds a timed event that began two hours before the day, for the
    /// timeline's "starts before the day" layout.
    static var wantsOvernightEvent: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyOvernight")
    }

    /// `-blockeyNoAutoInbox` stops `-blockeyStamp` from opening the inbox the way "Add my Workday"
    /// now does (Q7), so the banner stays visible on Today. `-blockeyNoTasks` seeds no inbox
    /// tasks, for the "zero open tasks, the tray must not open" case.
    static var suppressesAutoInbox: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyNoAutoInbox")
    }
    static var seedsNoTasks: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyNoTasks")
    }

    /// `-blockeyForceAccess denied|restricted|writeOnly|undetermined` makes `CalendarService`
    /// report that access (E8 screens). Read inside `refreshAccessStatus()`, so the scenePhase
    /// refresh cannot overwrite it. It changes only the observed value; no store is touched.
    static var forcedAccess: CalendarService.Access? {
        switch value(after: "-blockeyForceAccess") {
        case "denied": return .denied
        case "restricted": return .restricted
        case "writeOnly": return .writeOnly
        case "undetermined": return .undetermined
        default: return nil
        }
    }

    /// `-blockeySetupProblem` raises the "no calendar available" alert without creating anything.
    static var forcesSetupProblem: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeySetupProblem")
    }

    /// `-blockeyAvailability noCalendars|allHidden` overrides what `availability(ignoring:)` reports.
    static var forcedAvailability: CalendarAvailability? {
        switch value(after: "-blockeyAvailability") {
        case "noCalendars": return .noCalendars
        case "allHidden": return .allHidden
        default: return nil
        }
    }

    /// `-blockeyInvertedWindow` stores a planning window that ends before it starts (22:00 to
    /// 07:00), through the same defaults the Settings pickers write.
    static var wantsInvertedWindow: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyInvertedWindow")
    }

    /// Applies or undoes the inverted window for this launch. It runs on every launch (not only
    /// demo ones), so a run without the flag puts the owner's own window back instead of leaving
    /// 22:00 to 07:00 behind in the simulator's defaults. The prior values (or their absence) are
    /// kept under two private keys while the flag is in force.
    static func syncInvertedWindow() {
        let defaults = UserDefaults.standard
        let hold = "demoPriorWindow"
        let priorKeys = [SettingsKey.dayStartMinute, SettingsKey.dayEndMinute]
        if wantsInvertedWindow {
            if defaults.dictionary(forKey: hold) == nil {
                // -1 stands for "was unset" (NSNull is not a property-list type), so restoring
                // removes the key rather than pinning a default.
                defaults.set(Dictionary(uniqueKeysWithValues: priorKeys.map { key in
                    (key, defaults.object(forKey: key) as? Int ?? -1)
                }), forKey: hold)
            }
            defaults.set(22 * 60, forKey: SettingsKey.dayStartMinute)
            defaults.set(7 * 60, forKey: SettingsKey.dayEndMinute)
        } else if let prior = defaults.dictionary(forKey: hold) {
            for key in priorKeys {
                if let value = prior[key] as? Int, value >= 0 {
                    defaults.set(value, forKey: key)
                } else {
                    defaults.removeObject(forKey: key)
                }
            }
            defaults.removeObject(forKey: hold)
        }
    }

    /// `-blockeyStickyBanner` shows a failure warning that carries Undo, which must stay until
    /// dismissed; `-blockeyStickyDismiss` then taps its xmark's action after a moment.
    static var wantsStickyBanner: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyStickyBanner")
    }
    static var dismissesStickyBanner: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyStickyDismiss")
    }

    /// `-blockeyNoMeetings` skips the seeded demo meetings, so the no-calendars and all-hidden
    /// screens are shot as a real user would see them (nothing in the day).
    static var seedsNoMeetings: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyNoMeetings")
    }

    /// `-blockeyOverlap` adds a 60 minute block over the seeded "Sprint planning", so the overlap
    /// marker and the sheet's overlap row can be screenshotted. `-blockeySheetMinutes N` opens a
    /// block's sheet already edited to N minutes, which is how the past-midnight error is shown.
    static var wantsOverlap: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyOverlap")
    }
    static var sheetMinutes: Int? { value(after: "-blockeySheetMinutes").flatMap(Int.init) }

    /// `-blockeyHoldBanner` stops the banner timer, so a screenshot can catch it.
    static var holdsBanner: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyHoldBanner")
    }

    /// A run of back-to-back evening blocks, one of them only 30 minutes long.
    /// Short blocks are where the timeline's layout is under the most pressure,
    /// so this is the scenario worth being able to reproduce on demand.
    static var wantsEvening: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyEvening")
    }

    /// `-blockeyBoundary` seeds afternoon blocks of 15, 25, 27, 30, 40, 45 and 60 minutes, the
    /// lengths either side of the chip-density thresholds, with descenders and one Thai title, so
    /// a screenshot can show whether the measured line heights clip real text (E4 #14).
    static var wantsBoundary: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyBoundary")
    }

    /// `-blockeyUndoExercise` runs `exerciseUndo` against the real `CalendarService`.
    static var wantsUndoExercise: Bool {
        ProcessInfo.processInfo.arguments.contains("-blockeyUndoExercise")
    }

    /// Runs Undo through the real EventKit path, which unit tests cannot reach (they use a fake),
    /// and writes a PASS/FAIL report to `undo-exercise.txt` in the app's temporary directory.
    ///
    /// Works on the day two days after `date`, in the simulator's calendar, and clears that day
    /// afterwards, so the day on screen is untouched. It is inside the same
    /// `#if DEBUG && targetEnvironment(simulator)` gate as the rest of this file.
    @MainActor
    static func exerciseUndo(calendars: CalendarService, context: ModelContext, on date: Date) {
        let cal = Calendar.current
        let start = cal.startOfDay(for: date)
        let day = cal.date(byAdding: .day, value: 2, to: start) ?? start
        func at(_ hour: Int) -> Date { cal.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day }
        func span(_ a: Int, _ b: Int) -> TimeRange { TimeRange(start: at(a), end: at(b)) }

        var report: [String] = []
        func check(_ name: String, _ ok: Bool) { report.append("\(ok ? "PASS" : "FAIL") \(name)") }

        _ = try? calendars.deleteAllBlocks(on: day)
        let window = span(7, 22)
        let inputs = DayPlanInputs(date: day, now: at(6), isToday: false, window: window,
                                   plannableWindow: window, alarmMinutesBefore: nil,
                                   calendar: cal, hiddenCalendarIDs: [])
        let planner = DayPlanner(writer: calendars, context: context)
        let rows = [("Alpha", 13 * 60), ("Beta", 14 * 60), ("Gamma", 15 * 60)]
        let items = rows.map { TemplateStamper.Item(title: $0.0, startMinuteOfDay: $0.1, durationMinutes: 30) }
        let stampTemplate = StampTemplate(items: items,
                                          slugs: Dictionary(uniqueKeysWithValues: items.map { ($0.id, "deep") }))

        do {
            // 1. Start over, then Undo: token, notes and alarms must come back through EventKit.
            let source = UUID()
            let url = URL(string: "blockey://block/\(UUID().uuidString)?c=rest&t=\(source.uuidString)&x=keep")
            let token = BlockToken(url: url)
            try calendars.createBlock(title: "Write", range: span(9, 10), token: token,
                                      notes: "Bring the laptop", alarmOffsets: [-600, -3600])
            try calendars.createBlock(title: "Dentist", range: span(17, 18), token: nil,
                                      notes: "Ask about the crown", alarmOffsets: [])
            let stamped = try planner.replace(with: stampTemplate, inputs: inputs, openTasks: [])
            check("start over wrote 3 blocks", calendars.contents(for: day, ignoring: [], calendar: cal).blocks.count == 3)
            let outcome = try planner.undo(stamped.undo)
            let after = calendars.contents(for: day, ignoring: [], calendar: cal).blocks
            check("undo removed the 3 stamped blocks", outcome.blocksRemoved == 3)
            check("undo left exactly the 2 original blocks", Set(after.map(\.title)) == ["Write", "Dentist"] && after.count == 2)
            let write = after.first { $0.title == "Write" }
            check("original token restored verbatim (id, slug, source, unknown item)", write?.token == token)
            check("notes restored", write?.notes == "Bring the laptop")
            check("alarm offsets restored (got \(write?.alarmOffsets ?? []))", write?.alarmOffsets == [-3600, -600])
            check("range restored", write?.range == span(9, 10))
            let dentist = after.first { $0.title == "Dentist" }
            check("tokenless block recreated with a fresh token and its notes",
                  dentist?.token != nil && dentist?.notes == "Ask about the crown")
            // By title, not "no tasks at all": a store left over from an earlier demo run has some.
            let leftovers = (try? context.fetch(FetchDescriptor<TaskItem>(predicate: #Predicate { $0.title == "Write" }))) ?? []
            check("returned inbox task removed", leftovers.isEmpty)
            let again = try planner.undo(stamped.undo)
            check("second undo is a no-op", again.alreadyUndone
                  && calendars.contents(for: day, ignoring: [], calendar: cal).blocks.count == 2)

            // The new lookup: a token at +5 days is found, an unknown one is not, one at +9 is outside.
            let nearDay = cal.date(byAdding: .day, value: 5, to: day) ?? day
            let farDay = cal.date(byAdding: .day, value: 9, to: day) ?? day
            func tokenAt(_ d: Date) throws -> UUID {
                let t = BlockToken(categorySlug: "deep")
                let s = cal.date(bySettingHour: 9, minute: 0, second: 0, of: d) ?? d
                try calendars.createBlock(title: "Lookup", range: TimeRange(start: s, duration: 1800),
                                          token: t, notes: nil, alarmOffsets: [])
                return t.id
            }
            let nearID = try tokenAt(nearDay), farID = try tokenAt(farDay)
            let found = calendars.existingTokenIDs([nearID, farID, UUID()], around: day, days: 7, calendar: cal)
            check("existingTokenIDs finds +5 days, not +9 or unknown", found == [nearID])
            _ = try? calendars.deleteAllBlocks(on: nearDay)
            _ = try? calendars.deleteAllBlocks(on: farDay)

            // 2. A stamp where the user deleted one block: Removed 2 of 3.
            let keep = planner.stamp(stampTemplate, inputs: inputs, openTasks: [])
            if let victim = keep.created.first { try calendars.delete(victim) }
            let partial = try planner.undo(keep.undo)
            check("deleted block is reported: \(partial.message.text)", partial.message.text == "Removed 2 of 3 blocks")
            check("only the originals remain",
                  calendars.contents(for: day, ignoring: [], calendar: cal).blocks.count == 2)

            // 3. The update path keeps `c=` unless a slug is passed (task 3.6), through real EventKit.
            let tid = UUID(), tsrc = UUID()
            let thai = "u-งานบ้าน"
            let orig = BlockToken(url: URL(string: "blockey://block/\(tid.uuidString)?c=\(thai.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")&t=\(tsrc.uuidString)&x=keep"))
            try calendars.createBlock(title: "Custom", range: span(11, 12), token: orig, notes: nil, alarmOffsets: [])
            func current() -> Block? {
                calendars.contents(for: day, ignoring: [], calendar: cal).blocks.first { $0.token?.id == tid }
            }
            check("seeded custom-slug block reads back", current()?.categorySlug == thai)
            if let b = current() { try calendars.update(b, title: "Renamed") }
            check("title-only edit keeps token verbatim", current()?.token == orig && current()?.title == "Renamed")
            if let b = current() { try calendars.update(b, range: span(13, 14)) }
            check("time-only edit keeps token verbatim", current()?.token == orig && current()?.range == span(13, 14))
            if let b = current() { try calendars.update(b, categorySlug: "rest") }
            let swapped = current()?.token
            check("category edit changes only the slug",
                  swapped?.categorySlug == "rest" && swapped?.id == tid && swapped?.sourceTaskID == tsrc
                    && swapped?.unknownQueryItems == orig?.unknownQueryItems)
        } catch {
            report.append("FAIL threw: \(error.localizedDescription)")
        }

        _ = try? calendars.deleteAllBlocks(on: day)
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("undo-exercise.txt")
        try? report.joined(separator: "\n").write(to: path, atomically: true, encoding: .utf8)
    }

    @MainActor
    private static func seedCustomCategories(context: ModelContext) {
        func make(_ slug: String, _ name: String, _ symbol: String, palette: Int, sort: Int,
                  archived: Bool = false) {
            let value = CategoryDefinitionValue(slug: slug, name: name, emoji: "\u{1F4D6}", symbolName: symbol,
                                                paletteIndex: palette, customColorHex: nil, sortIndex: sort,
                                                archivedAt: archived ? .now : nil)
            _ = try? CategoryDefinition.insertIfFree(value, in: context)
        }
        make("u-reading", "Reading", "book.fill", palette: 8, sort: 6)
        make("u-old-project", "Old project", "archivebox.fill", palette: 10, sort: 7, archived: true)
        if wantsManyCategories {
            make("u-garden", "Garden", "leaf.fill", palette: 9, sort: 8)
            make("u-family", "Family and friends and a very long name", "heart.fill", palette: 4, sort: 9)
        }
        try? context.save()
    }

    @MainActor
    static func apply(calendars: CalendarService, context: ModelContext, on date: Date) {
        // Blocks live in the calendar and survive app reinstalls, so a repeat
        // demo run would stack a second plan on top of the first.
        _ = try? calendars.deleteAllBlocks(on: date)
        if seedsNoMeetings {
            // Simulator events outlive the app, so earlier demo runs left their meetings behind.
            calendars.clearDemoMeetings(on: date)
        } else {
            calendars.seedDemoMeetings(on: date)
        }
        if wantsOvernightEvent { calendars.seedDemoOvernightEvent(on: date) }
        calendars.seedDemoHistory(now: date)
        if wantsUndoExercise { exerciseUndo(calendars: calendars, context: context, on: date) }

        if wantsEvening {
            let evening: [(String, Int, Int, BlockCategory)] = [
                ("Running",        17 * 60 + 30, 120, .health),
                ("Eating",         19 * 60 + 30,  90, .rest),
                ("Reading",        21 * 60,       30, .deepWork),
                ("Shower & Relax", 21 * 60 + 30,  60, .rest),
                ("Vitamins",       22 * 60 + 30,  15, .health)
            ]
            for (title, startMinute, minutes, category) in evening {
                let start = DaySchedule.timeOfDay(startMinute, on: date)
                _ = try? calendars.createBlock(title: title,
                                               range: TimeRange(start: start,
                                                                duration: TimeInterval(minutes * 60)),
                                               categorySlug: category.rawValue)
            }
        }

        if wantsBoundary {
            let boundary: [(String, Int, Int, BlockCategory)] = [
                ("Gyp jumpy", 12 * 60,           25, .deepWork),
                ("อ่านหนังสือ", 12 * 60 + 30,     27, .rest),
                ("Quick typography", 13 * 60,    40, .health),
                ("Pay gypsy", 13 * 60 + 45,      15, .deepWork),
                ("Gym yoga jqy", 14 * 60 + 30,   30, .health),
                ("Typography gyp jqy", 15 * 60 + 5, 45, .rest),
                ("Deep jumpy gyp", 17 * 60,      60, .deepWork),
                ("ทบทวนบทเรียน", 18 * 60 + 10,    15, .rest)
            ]
            for (title, startMinute, minutes, category) in boundary {
                let start = DaySchedule.timeOfDay(startMinute, on: date)
                _ = try? calendars.createBlock(title: title,
                                               range: TimeRange(start: start,
                                                                duration: TimeInterval(minutes * 60)),
                                               categorySlug: category.rawValue)
            }
        }

        if wantsOverlap {
            // Over the demo "Sprint planning" (16:00 to 16:45), starting half an hour early. Afternoon,
            // because that is where the canvas rests in the simulator.
            let start = DaySchedule.timeOfDay(15 * 60 + 30, on: date)
            _ = try? calendars.createBlock(title: "Notes",
                                           range: TimeRange(start: start, duration: 3600),
                                           categorySlug: BlockCategory.deepWork.rawValue)
        }

        if wantsCustomCategories || wantsManyCategories {
            seedCustomCategories(context: context)
            for (title, hour, slug) in [("Novel", 14, "u-reading"),
                                        ("Oldproject", 15, "u-old-project"),
                                        ("Parcel", 16, "u-errands")] {
                let start = DaySchedule.timeOfDay(hour * 60, on: date)
                _ = try? calendars.createBlock(title: title,
                                               range: TimeRange(start: start, duration: 3600),
                                               categorySlug: slug)
            }
        }

        let tasks = [
            TaskItem(title: "Write the launch post", estimatedMinutes: 90, category: .deepWork, sortIndex: 0),
            TaskItem(title: "Review pull requests", estimatedMinutes: 45, category: .admin, sortIndex: 1),
            TaskItem(title: "Call the accountant", estimatedMinutes: 30, category: .admin, sortIndex: 2),
            TaskItem(title: "Gym", estimatedMinutes: 60, category: .health, sortIndex: 3)
        ]
        if !seedsNoTasks { for task in tasks { context.insert(task) } }
    }
}
#endif
