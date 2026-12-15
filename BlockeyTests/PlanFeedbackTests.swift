import Testing
@testable import Blockey

@Suite("Plan feedback")
struct PlanFeedbackTests {
    @Test func startsQuietSoTheFirstRenderNeverFires() {
        #expect(PlanFeedback().id == 0)
    }

    @Test func theSameOutcomeTwiceIsTwoDifferentValues() {
        var feedback = PlanFeedback()
        feedback.fire(.success)
        let first = feedback
        feedback.fire(.success)
        #expect(first != feedback)
        #expect(feedback.kind == .success)
    }

    @Test func kindFollowsTheMessage() {
        #expect(PlanFeedback.kind(isWarning: false) == .success)
        #expect(PlanFeedback.kind(isWarning: true) == .warning)
        var feedback = PlanFeedback()
        feedback.fire(.error)
        #expect(feedback.kind == .error)
    }
}
