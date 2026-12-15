import Testing
import Foundation
@testable import Blockey

/// E10 (issue #27): when the welcome slides show, and the limits on their copy.
@Suite("Welcome slides")
struct WelcomeTests {

    private let allAccess: [CalendarService.Access] = [.undetermined, .granted, .denied, .restricted, .writeOnly]

    @Test("Fresh install with access undetermined shows the slides")
    func freshShows() {
        #expect(WelcomePolicy.shouldShow(hasSeenWelcome: false, access: .undetermined))
    }

    @Test("Once the flag is set the slides never show, whatever the access")
    func seenHides() {
        for access in allAccess {
            #expect(!WelcomePolicy.shouldShow(hasSeenWelcome: true, access: access))
        }
    }

    @Test("Any decided access hides the slides, so existing users never see them")
    func decidedHides() {
        for access in [CalendarService.Access.granted, .denied, .restricted, .writeOnly] {
            #expect(!WelcomePolicy.shouldShow(hasSeenWelcome: false, access: access))
        }
    }

    @Test("The seeding flag is not a signal: seeding true, access undetermined, flag unset shows")
    func seedingFlagIsIrrelevant() {
        // ADR 009 seeds before the first frame, so a fresh install has this flag set already. The
        // policy takes no such input; this pins the rule through a real UserDefaults suite.
        let suite = "WelcomeTests-seeding"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: SettingsKey.hasSeededTemplates)
        let seen = defaults.bool(forKey: SettingsKey.hasSeenWelcome)
        #expect(!seen)
        #expect(WelcomePolicy.shouldShow(hasSeenWelcome: seen, access: .undetermined))
        #expect(RootScreen.screen(for: .undetermined, hasSeenWelcome: seen) == .welcome)
    }

    @Test("The welcome flag is a one-time flag and is not in the backup")
    func flagNotBackedUp() throws {
        let source = try String(contentsOf: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Blockey/Models/Backup.swift"), encoding: .utf8)
        #expect(!source.contains("hasSeenWelcome"))
        #expect(SettingsKey.hasSeenWelcome == "hasSeenWelcome")
    }

    @Test("Four pages, replay shows three")
    func pageCounts() {
        #expect(WelcomeCopy.pages.count == 4)
        #expect(WelcomeCopy.replayPageCount == 3)
    }

    @Test("Headlines and bodies stay within the limits set from the approved copy")
    func limits() {
        for page in WelcomeCopy.pages {
            #expect(page.headline.split(separator: " ").count <= WelcomeCopy.limits.headlineWords, "\(page.headline)")
            #expect(page.body.count <= WelcomeCopy.limits.bodyCharacters, "\(page.body)")
            #expect(!page.headline.isEmpty && !page.body.isEmpty)
        }
    }

    @Test("Slide 1 body is the approved sentence")
    func slideOneBody() {
        #expect(WelcomeCopy.pages[0].body == "A block is time you plan for one task.")
    }

    @Test("No em dash or en dash anywhere in the copy")
    func noDashes() {
        for string in WelcomeCopy.allStrings {
            #expect(!string.contains("\u{2014}"), "\(string)")
            #expect(!string.contains("\u{2013}"), "\(string)")
        }
    }

    @Test("The position string reads Page n of m")
    func position() {
        #expect(WelcomeCopy.position(2, of: 4) == "Page 2 of 4")
    }
}
