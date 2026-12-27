import XCTest
@testable import GymProbeCore

final class SetInputTests: XCTestCase {
    func testRepsCanBeClearedBeforeEnteringReplacement() {
        var input = EditableSetInput(weight: 60, reps: 20)
        var persisted = SetEntry(weight: 60, reps: 20, completed: true)
        for text in ["2", ""] {
            input.repsText = text
            persisted = input.applyingEdit(to: persisted)
            XCTAssertEqual(input.repsText, text)
            XCTAssertFalse(persisted.completed)
        }
        XCTAssertEqual(persisted.reps, 2)
        XCTAssertFalse(input.canComplete)
        input.repsText = "12"
        persisted = input.applyingEdit(to: persisted)
        XCTAssertEqual(input.repsText, "12")
        XCTAssertEqual(persisted.reps, 12)
        XCTAssertTrue(input.canComplete)
    }

    func testWeightCanBeEmptyAndAcceptsEitherDecimalSeparator() {
        var input = EditableSetInput(weight: 20, reps: 12, locale: Locale(identifier: "pt_PT"))
        var persisted = SetEntry(weight: 20, reps: 12, completed: true)
        for text in ["2", ""] {
            input.weightText = text
            persisted = input.applyingEdit(to: persisted)
            XCTAssertEqual(input.weightText, text)
            XCTAssertFalse(persisted.completed)
        }
        XCTAssertFalse(input.canComplete)
        XCTAssertEqual(persisted.weight, 2)
        for text in ["12,5", "12.5"] {
            input.weightText = text
            XCTAssertEqual(input.weight, 12.5)
            XCTAssertTrue(input.canComplete)
        }
        input.weightText = "0"
        XCTAssertTrue(input.canComplete)
        input.repsText = "0"
        XCTAssertFalse(input.canComplete)
    }

    func testInvalidDraftUnchecksCompletedSetWithoutReplacingValidValues() {
        let original = SetEntry(weight: 20, reps: 12, completed: true)
        for text in ["", "-1", "12,", "NaN", "2001", "1e2"] {
            var input = EditableSetInput(weight: 20, reps: 12)
            input.weightText = text
            let result = input.applyingEdit(to: original)
            XCTAssertFalse(result.completed)
            XCTAssertEqual(result.weight, 20)
            XCTAssertFalse(input.canComplete)
            XCTAssertEqual(input.weightText, text)
        }
    }
}
