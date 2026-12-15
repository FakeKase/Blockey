import Testing
import Foundation
@testable import Blockey

@Suite("SettingsWindow: the Day ends picker and midnight")
struct SettingsWindowTests {

    @Test func midnightIsStoredAsTheEndOfTheDay() {
        #expect(SettingsWindow.storedEndMinute(hour: 0, minute: 0) == 1440)
    }

    @Test func otherTimesAreStoredAsTheyAre() {
        #expect(SettingsWindow.storedEndMinute(hour: 0, minute: 5) == 5)
        #expect(SettingsWindow.storedEndMinute(hour: 22, minute: 0) == 1320)
        #expect(SettingsWindow.storedEndMinute(hour: 23, minute: 59) == 1439)
    }

    @Test func storedEndOfDayDisplaysAsMidnight() {
        #expect(SettingsWindow.displayedMinute(forStoredEnd: 1440) == 0)
        #expect(SettingsWindow.displayedMinute(forStoredEnd: 1320) == 1320)
        #expect(SettingsWindow.displayedMinute(forStoredEnd: 0) == 0)
    }

    @Test func roundTripsEveryMinuteOfTheDay() {
        for minuteOfDay in 0..<1440 {
            let stored = SettingsWindow.storedEndMinute(hour: minuteOfDay / 60, minute: minuteOfDay % 60)
            #expect(SettingsWindow.displayedMinute(forStoredEnd: stored) == minuteOfDay)
        }
    }

    @Test func midnightEndMakesAValidWindowAndAnOvernightOneStaysFlagged() {
        let end = SettingsWindow.storedEndMinute(hour: 0, minute: 0)
        #expect(DaySchedule.windowProblem(startMinute: 7 * 60, endMinute: end) == nil)
        // 22:00 to 02:00 crosses midnight, which is unsupported and must still be reported.
        let overnight = SettingsWindow.storedEndMinute(hour: 2, minute: 0)
        #expect(DaySchedule.windowProblem(startMinute: 22 * 60, endMinute: overnight) == .endNotAfterStart)
    }

    @Test func aStoredEndOfZeroIsReadAsMidnight() {
        // Before E8 the picker stored 12:00 AM as 0. It must read as 1440 without rewriting.
        #expect(DaySchedule.effectiveEndMinute(stored: 0) == 1440)
        #expect(DaySchedule.effectiveEndMinute(stored: 1320) == 1320)
        #expect(DaySchedule.windowProblem(startMinute: 420, endMinute: 0) != nil)
        #expect(DaySchedule.windowProblem(startMinute: 420,
                                          endMinute: DaySchedule.effectiveEndMinute(stored: 0)) == nil)
        // The picker shows it as 12:00 AM, as it would for a freshly stored 1440.
        #expect(SettingsWindow.displayedMinute(forStoredEnd: 0) == 0)
    }

    @Test func aStoredEndOfZeroBuildsAFullWindow() {
        let day = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        let window = DaySchedule.window(for: day, startMinute: 7 * 60,
                                        endMinute: DaySchedule.effectiveEndMinute(stored: 0))
        #expect(window.duration == 17 * 3600)
    }

    @Test func settingsReadItBackAsMidnight() throws {
        let defaults = try #require(UserDefaults(suiteName: "SettingsWindowTests-\(UUID().uuidString)"))
        defaults.set(0, forKey: SettingsKey.dayEndMinute)
        let settings = BlockeyBackup.Settings.read(from: defaults)
        #expect(settings.dayEndMinute == 1440)
        // Stored data is untouched.
        #expect(defaults.integer(forKey: SettingsKey.dayEndMinute) == 0)
    }
}
