import Testing
import Foundation
import EventKit
import SwiftData
@testable import Blockey

/// ADR 009 steps 1, 2 and 4: access mapping, which screen shows, the planning window rule,
/// calendar availability, and starter seeding. Nothing here touches an event store.
@Suite("Access states")
struct AccessStateTests {

    @Test("Every EventKit status maps to one Access case")
    func mapping() {
        #expect(CalendarService.Access.from(.fullAccess) == .granted)
        #expect(CalendarService.Access.from(.writeOnly) == .writeOnly)
        #expect(CalendarService.Access.from(.denied) == .denied)
        #expect(CalendarService.Access.from(.restricted) == .restricted)
        #expect(CalendarService.Access.from(.notDetermined) == .undetermined)
    }

    // The deprecated `.authorized` has the same raw value as `.fullAccess` (3), so it cannot be
    // told apart and needs no case of its own.

    @Test("Only granted may read or write")
    func onlyGrantedIsGranted() {
        #expect(CalendarService.Access.granted.isGranted)
        for access in [CalendarService.Access.undetermined, .denied, .restricted, .writeOnly] {
            #expect(!access.isGranted)
        }
    }

    @Test("Each access state has one screen")
    func screens() {
        for seen in [true, false] {
            #expect(RootScreen.screen(for: .granted, hasSeenWelcome: seen) == .today)
            #expect(RootScreen.screen(for: .denied, hasSeenWelcome: seen) == .blocked(.denied))
            #expect(RootScreen.screen(for: .restricted, hasSeenWelcome: seen) == .blocked(.restricted))
            #expect(RootScreen.screen(for: .writeOnly, hasSeenWelcome: seen) == .blocked(.writeOnly))
        }
        // The slides are first run only; once seen, the fallback ask stays (E10, ADR 009 decision 5).
        #expect(RootScreen.screen(for: .undetermined, hasSeenWelcome: false) == .welcome)
        #expect(RootScreen.screen(for: .undetermined, hasSeenWelcome: true) == .asking)
    }
}

@Suite("Permission copy")
struct PermissionCopyTests {

    @Test("Denied and write-only offer Open Settings; restricted does not, it would be a dead end")
    func buttons() {
        #expect(PermissionCopy.screen(for: .denied).buttonTitle == "Open Settings")
        #expect(PermissionCopy.screen(for: .writeOnly).buttonTitle == "Open Settings")
        #expect(PermissionCopy.screen(for: .restricted).buttonTitle == nil)
    }

    @Test("Write-only copy says Add Only cannot read meetings or blocks and asks for Full Access")
    func writeOnlyWording() {
        let copy = PermissionCopy.screen(for: .writeOnly)
        #expect(copy.message == "Blockey has Add Only access, which lets it add events but not read any. So it cannot see your meetings or the blocks it adds, and it cannot plan your day. Open Settings, tap Calendars, then choose Full Access.")
    }

    @Test("Restricted copy names Screen Time and the managed-profile route, and has no button")
    func restrictedWording() {
        let copy = PermissionCopy.screen(for: .restricted)
        #expect(copy.title == "Calendar access is restricted")
        #expect(copy.message.contains("Content & Privacy Restrictions"))
        #expect(copy.buttonTitle == nil)
    }

    @Test("The alert title does not repeat the message")
    func alertTitleIsDistinct() {
        #expect(!PermissionCopy.noCalendarAlertMessage.contains(PermissionCopy.noCalendarAlertTitle))
        #expect(PermissionCopy.noCalendarAlertTitle != PermissionCopy.noCalendarAlertMessage)
    }

    @Test("Empty-state copy is the agreed wording")
    func emptyStateWording() {
        #expect(PermissionCopy.availabilityMessage(for: .noCalendars)
                == "This iPhone has no calendars yet, so there are no meetings to plan around. Blocks still work. To bring meetings in, add a calendar account in the iPhone\u{2019}s Settings app.")
        #expect(PermissionCopy.availabilityMessage(for: .allHidden)
                == "All your calendars are hidden in Blockey, so it is not planning around your meetings. Show one in Blockey\u{2019}s Settings.")
    }

    @Test("The three screens are distinct")
    func distinct() {
        let all = [RootScreen.BlockedReason.denied, .restricted, .writeOnly].map(PermissionCopy.screen(for:))
        #expect(Set(all.map(\.title)).count == 3)
        #expect(Set(all.map(\.message)).count == 3)
    }

    @Test("The setup alert repeats the service's own error text")
    @MainActor func alertMatchesFailureText() {
        #expect(PermissionCopy.noCalendarAlertMessage
                == CalendarService.Failure.noCalendarAvailable.errorDescription)
    }

    @Test("Availability copy exists for the two empty states only")
    func availabilityCopy() {
        #expect(PermissionCopy.availabilityMessage(for: .ready) == nil)
        #expect(PermissionCopy.availabilityMessage(for: .noCalendars) != nil)
        #expect(PermissionCopy.availabilityMessage(for: .allHidden) != nil)
    }

    @Test("No copy uses an em dash")
    func noEmDashes() {
        var strings = [PermissionCopy.noCalendarAlertTitle, PermissionCopy.noCalendarAlertMessage,
                       PermissionCopy.invalidWindow]
        for reason in [RootScreen.BlockedReason.denied, .restricted, .writeOnly] {
            let s = PermissionCopy.screen(for: reason)
            strings += [s.title, s.message]
        }
        strings += [CalendarAvailability.noCalendars, .allHidden].compactMap(PermissionCopy.availabilityMessage(for:))
        #expect(strings.allSatisfy { !$0.contains("\u{2014}") })
    }
}

@Suite("Planning window rule")
struct WindowProblemTests {

    @Test("A valid window has no problem")
    func valid() {
        #expect(DaySchedule.windowProblem(startMinute: 420, endMinute: 1320) == nil)
        #expect(DaySchedule.windowProblem(startMinute: 0, endMinute: 1440) == nil)
        #expect(DaySchedule.windowProblem(startMinute: 0, endMinute: 1) == nil)
        #expect(DaySchedule.windowProblem(startMinute: 1439, endMinute: 1440) == nil)
    }

    @Test("An end at or before the start is endNotAfterStart")
    func inverted() {
        #expect(DaySchedule.windowProblem(startMinute: 600, endMinute: 600) == .endNotAfterStart)
        #expect(DaySchedule.windowProblem(startMinute: 900, endMinute: 600) == .endNotAfterStart)
        // Overnight windows are unsupported this sprint.
        #expect(DaySchedule.windowProblem(startMinute: 1320, endMinute: 120) == .endNotAfterStart)
    }

    @Test("A minute outside 0 to 1440 is outOfRange")
    func outOfRange() {
        #expect(DaySchedule.windowProblem(startMinute: -1, endMinute: 600) == .outOfRange)
        #expect(DaySchedule.windowProblem(startMinute: 420, endMinute: 1441) == .outOfRange)
        #expect(DaySchedule.windowProblem(startMinute: 1441, endMinute: 1500) == .outOfRange)
    }

    @Test("An inverted window degrades to an empty range with no gaps")
    func invertedWindowIsEmpty() {
        let calendar = Calendar.current
        let day = TestDates.ordinaryDay(weekday: 2)
        let window = DaySchedule.window(for: day, startMinute: 900, endMinute: 600, calendar: calendar)
        #expect(window.isEmpty)
        #expect(DaySchedule.gaps(busy: [], within: window).isEmpty)
    }

    @Test("A window ending at 1440 ends at the next midnight, also across a DST change")
    func midnightEnd() throws {
        let calendar = Calendar.current
        let day = TestDates.ordinaryDay(weekday: 2)
        let window = DaySchedule.window(for: day, startMinute: 420, endMinute: 1440, calendar: calendar)
        let nextMidnight = try #require(calendar.date(byAdding: .day, value: 1,
                                                      to: calendar.startOfDay(for: day)))
        #expect(window.end == nextMidnight)

        // A zone with a spring-forward and a fall-back day, whatever the machine's own zone is.
        var zoned = Calendar(identifier: .gregorian)
        zoned.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        for (y, m, d) in [(2027, 3, 14), (2027, 11, 7)] {
            let date = try #require(zoned.date(from: DateComponents(year: y, month: m, day: d, hour: 12)))
            let w = DaySchedule.window(for: date, startMinute: 420, endMinute: 1440, calendar: zoned)
            let next = try #require(zoned.date(byAdding: .day, value: 1, to: zoned.startOfDay(for: date)))
            #expect(w.end == next)
        }
    }
}

@Suite("Calendar availability")
struct CalendarAvailabilityTests {

    @Test("No calendars at all")
    func none() {
        #expect(CalendarAvailability.resolve(calendarIDs: [], hidden: []) == .noCalendars)
        // Hidden IDs that match nothing change nothing.
        #expect(CalendarAvailability.resolve(calendarIDs: [], hidden: ["a"]) == .noCalendars)
    }

    @Test("Calendars exist and none is hidden, or only some are")
    func ready() {
        #expect(CalendarAvailability.resolve(calendarIDs: ["a", "b"], hidden: []) == .ready)
        #expect(CalendarAvailability.resolve(calendarIDs: ["a", "b"], hidden: ["a"]) == .ready)
        #expect(CalendarAvailability.resolve(calendarIDs: ["a"], hidden: ["gone"]) == .ready)
    }

    @Test("Every calendar hidden")
    func allHidden() {
        #expect(CalendarAvailability.resolve(calendarIDs: ["a", "b"], hidden: ["a", "b"]) == .allHidden)
        #expect(CalendarAvailability.resolve(calendarIDs: ["a"], hidden: ["a", "gone"]) == .allHidden)
    }
}

@Suite("Starter data seeding")
@MainActor
struct StarterSeedingTests {

    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: TaskItem.self, DayTemplate.self, TemplateRow.self, TemplateAssignment.self,
            ActivityDay.self, CategoryDefinition.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        return ModelContext(container)
    }

    private func makeDefaults() throws -> UserDefaults {
        let name = "StarterSeedingTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("A fresh store gets two templates, eight rows and seven assignments, and the flag is set")
    func seedsOnce() throws {
        let context = try makeContext()
        let defaults = try makeDefaults()
        StarterData.seedIfNeeded(context: context, defaults: defaults)

        #expect(try context.fetch(FetchDescriptor<DayTemplate>()).count == 2)
        #expect(try context.fetch(FetchDescriptor<TemplateRow>()).count == 8)
        #expect(try context.fetch(FetchDescriptor<TemplateAssignment>()).count == 7)
        #expect(defaults.bool(forKey: SettingsKey.hasSeededTemplates))
    }

    @Test("A second call adds nothing")
    func idempotent() throws {
        let context = try makeContext()
        let defaults = try makeDefaults()
        StarterData.seedIfNeeded(context: context, defaults: defaults)
        StarterData.seedIfNeeded(context: context, defaults: defaults)
        #expect(try context.fetch(FetchDescriptor<DayTemplate>()).count == 2)
    }

    @Test("An already-seeded flag stops seeding, and does not touch the real preferences")
    func flagGuards() throws {
        let context = try makeContext()
        let defaults = try makeDefaults()
        defaults.set(true, forKey: SettingsKey.hasSeededTemplates)
        StarterData.seedIfNeeded(context: context, defaults: defaults)
        #expect(try context.fetch(FetchDescriptor<DayTemplate>()).isEmpty)
    }
}
