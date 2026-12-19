import Testing
import SwiftUI
@testable import Blockey

/// The Today bottom bar's decisions (To do, Add, Plan), pinned without rendering anything.
@Suite("Today bottom bar rules")
struct TodayBottomBarRulesTests {

    // MARK: To do badge

    @Test("The count badge is hidden at zero and shows the capped count above it")
    func badge() {
        #expect(TodayBottomBarRules.badgeText(openTaskCount: 0) == nil)
        #expect(TodayBottomBarRules.badgeText(openTaskCount: -1) == nil)
        #expect(TodayBottomBarRules.badgeText(openTaskCount: 1) == "1")
        #expect(TodayBottomBarRules.badgeText(openTaskCount: 99) == "99")
        #expect(TodayBottomBarRules.badgeText(openTaskCount: 100) == "99+")
    }

    // MARK: Which items are enabled

    @Test("A plannable day with room enables all three")
    func plannable() {
        let e = TodayBottomBarRules.enabled(isPastDay: false, hasFreeSlot: true)
        #expect(e.todo && e.add && e.plan)
    }

    @Test("A full day disables Add only: Plan can still stamp, To do still opens")
    func fullDay() {
        let e = TodayBottomBarRules.enabled(isPastDay: false, hasFreeSlot: false)
        #expect(e.todo && !e.add && e.plan)
    }

    @Test("A day that has passed disables Add and Plan and keeps To do, free slot or not")
    func pastDay() {
        for slot in [true, false] {
            let e = TodayBottomBarRules.enabled(isPastDay: true, hasFreeSlot: slot)
            #expect(e.todo && !e.add && !e.plan)
        }
    }

    // MARK: Labels under the icons

    @Test("Labels show up to accessibility1 and hide above it")
    func labels() {
        #expect(TodayBottomBarRules.showsLabels(DynamicTypeSize.large))
        #expect(TodayBottomBarRules.showsLabels(DynamicTypeSize.xxxLarge))
        #expect(TodayBottomBarRules.showsLabels(DynamicTypeSize.accessibility1))
        #expect(!TodayBottomBarRules.showsLabels(DynamicTypeSize.accessibility2))
        #expect(!TodayBottomBarRules.showsLabels(DynamicTypeSize.accessibility5))
    }

    // MARK: VoiceOver

    @Test("Add and Plan are spoken as actions, not as the short visible words")
    func spoken() {
        #expect(TodayBottomBarRules.addLabel == "Add a block")
        #expect(TodayBottomBarRules.planLabel == "Plan the day")
    }

    @Test("The Plan hint says what it opens")
    func planHint() {
        #expect(TodayBottomBarRules.planHint(templateName: "Workday") == "Adds your Workday to this day")
        #expect(TodayBottomBarRules.planHint(templateName: nil) == "Opens your templates")
    }

    @Test("Add explains a disabled state only when the window itself is the problem")
    func addHint() {
        #expect(TodayBottomBarRules.addHint(windowProblem: true) == "Check the planning window in Blockey\u{2019}s Settings")
        #expect(TodayBottomBarRules.addHint(windowProblem: false) == "")
    }
}
