import Testing
@testable import Blockey

/// E7 (#17): `15.0h` becomes `15h`. Fractions keep their one decimal.
@Suite("Template copy")
struct TemplateCopyTests {

    @Test(arguments: [
        (0, "0h"), (30, "0.5h"), (45, "0.8h"), (60, "1h"), (90, "1.5h"),
        (600, "10h"), (900, "15h"), (930, "15.5h")
    ])
    func hoursDropsATrailingZeroOnly(minutes: Int, expected: String) {
        #expect(TemplateCopy.hours(minutes: minutes) == expected)
    }

    @Test func subtitleMatchesTheOldShapeWithoutTheZero() {
        #expect(TemplateCopy.subtitle(blockCount: 1, totalMinutes: 60) == "1 block \u{00B7} 1h")
        #expect(TemplateCopy.subtitle(blockCount: 3, totalMinutes: 900) == "3 blocks \u{00B7} 15h")
        #expect(TemplateCopy.subtitle(blockCount: 2, totalMinutes: 90) == "2 blocks \u{00B7} 1.5h")
    }

    @Test func anEmptyTemplateSaysEmpty() {
        #expect(TemplateCopy.subtitle(blockCount: 0, totalMinutes: 0) == "Empty")
    }

    @Test func floatNoiseNearAWholeHourStillReadsWhole() {
        #expect(TemplateCopy.hours(minutes: 59) == "1h")
        #expect(TemplateCopy.hours(minutes: 61) == "1h")
    }

    @Test func negativeMinutesKeepTheirSignAndNeverPrintNegativeZero() {
        #expect(TemplateCopy.hours(minutes: -90) == "-1.5h")
        #expect(TemplateCopy.hours(minutes: -1) == "0h")
    }

    @Test func aHugeTotalDoesNotTrap() {
        #expect(TemplateCopy.hours(minutes: Int.max).hasSuffix("h"))
        #expect(TemplateCopy.hours(minutes: 60_000) == "1000h")
    }
}
