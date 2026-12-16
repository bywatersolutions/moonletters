import XCTest
@testable import MoonlettersCore

final class TriggerTrackerTests: XCTestCase {
    @discardableResult
    func type(_ text: String, into tracker: inout TriggerTracker) -> TrackerEvent {
        var last = TrackerEvent.none
        for character in text { last = tracker.type(character) }
        return last
    }

    func testTriggerActivates() {
        var tracker = TriggerTracker(trigger: ":::")
        XCTAssertEqual(type("hello :::", into: &tracker), .activated)
        XCTAssertEqual(tracker.query, "")
        XCTAssertEqual(type("smi", into: &tracker), .queryChanged("smi"))
        XCTAssertEqual(tracker.typedLength, 6)
    }

    func testShorterColonRunsDoNotActivate() {
        var tracker = TriggerTracker(trigger: ":::")
        type("note: a::b ::smile", into: &tracker)
        XCTAssertFalse(tracker.isActive)
    }

    func testShortcodePunctuationExtendsQuery() {
        var tracker = TriggerTracker(trigger: ":::")
        XCTAssertEqual(type(":::+1", into: &tracker), .queryChanged("+1"))
        XCTAssertEqual(type("_x-2", into: &tracker), .queryChanged("+1_x-2"))
    }

    func testSpaceCancels() {
        var tracker = TriggerTracker(trigger: ":::")
        type(":::smi", into: &tracker)
        XCTAssertEqual(tracker.type(" "), .cancelled)
        XCTAssertFalse(tracker.isActive)
    }

    func testBackspaceShortensQueryThenCancels() {
        var tracker = TriggerTracker(trigger: ":::")
        type(":::sm", into: &tracker)
        XCTAssertEqual(tracker.backspace(), .queryChanged("s"))
        XCTAssertEqual(tracker.backspace(), .queryChanged(""))
        XCTAssertTrue(tracker.isActive)
        XCTAssertEqual(tracker.backspace(), .cancelled)
        XCTAssertFalse(tracker.isActive)
    }

    func testBackspaceWhileIdleKeepsPartialTrigger() {
        var tracker = TriggerTracker(trigger: ":::")
        type("::x", into: &tracker)
        XCTAssertEqual(tracker.backspace(), .none)
        XCTAssertEqual(tracker.type(":"), .activated)
    }

    func testResetCancelsOnlyWhenActive() {
        var tracker = TriggerTracker(trigger: ":::")
        XCTAssertEqual(tracker.reset(), .none)
        type("::", into: &tracker)
        XCTAssertEqual(tracker.reset(), .none)
        XCTAssertEqual(tracker.type(":"), .none)
        type("::smi", into: &tracker)
        XCTAssertEqual(tracker.reset(), .cancelled)
    }

    func testCustomTrigger() {
        var tracker = TriggerTracker(trigger: ";;")
        XCTAssertEqual(type(";;", into: &tracker), .activated)
        tracker.reset()
        XCTAssertEqual(type(":::", into: &tracker), .none)

        var single = TriggerTracker(trigger: ":")
        XCTAssertEqual(type("a:", into: &single), .activated)
    }
}
