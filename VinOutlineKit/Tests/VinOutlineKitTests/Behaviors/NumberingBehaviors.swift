//
//  NumberingBehaviors.swift
//  VinOutlineKitTests
//
//  NM-001, NM-006..009: the number each row shows for the outline's numbering style.
//  (Numbering in the Markdown List export is NM-004, in ExportMarkdownBehaviors.)
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
@testable import VinOutlineKit

@Suite("Numbering")
final class NumberingBehaviors: VOKTestCase {

	/// The number of each row on screen, in order. A row with no number shows "-".
	private func numbers(_ outline: Outline) -> [String] {
		(outline.shadowTable ?? []).map { $0.outlineNumbering ?? "-" }
	}

	/// `count` rows at the top level, then each following line of `lines`.
	private func siblings(_ count: Int, under parent: String? = nil) -> String {
		if let parent {
			return "- \(parent)\n" + (1...count).map { "  - Child \($0)" }.joined(separator: "\n")
		}
		return (1...count).map { "- Row \($0)" }.joined(separator: "\n")
	}

	@Test("NM-001 None shows no numbers; Simple numbers rows among their siblings; Decimal prefixes the parent's number")
	func nm001() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- A
			  - A1
			    - A1a
			  - A2
			- B
			""")
		defer { deleteAccountManager(accountManager) }

		outline.numberingStyle = Outline.NumberingStyle.none
		#expect(numbers(outline) == ["-", "-", "-", "-", "-"])

		outline.numberingStyle = .simple
		#expect(numbers(outline) == ["1.", "1.", "1.", "2.", "2."])

		outline.numberingStyle = .decimal
		#expect(numbers(outline) == ["1.", "1.1.", "1.1.1.", "1.2.", "2."])

		outline.numberingStyle = .legal
		#expect(numbers(outline) == ["I.", "A.", "1.", "B.", "II."])
	}

	@Test("NM-008 Legal numbering uses a different form for each level: I., A., 1., a., (1), (a), (i), then (??)")
	func nm008() async throws {
		// One row per level, eight levels deep.
		let chain = (0..<8).map { String(repeating: "  ", count: $0) + "- Level \($0 + 1)" }.joined(separator: "\n")
		let (outline, accountManager) = try await makeOutline(chain)
		defer { deleteAccountManager(accountManager) }

		outline.numberingStyle = .legal
		#expect(numbers(outline) == ["I.", "A.", "1.", "a.", "(1)", "(a)", "(i)", "(??)"])
	}

	@Test("NM-009 Legal numbering counts on in Roman numerals and letters: IV., XIV., XL. and Z., AA., AB.")
	func nm009() async throws {
		let (outline, accountManager) = try await makeOutline(siblings(40))
		defer { deleteAccountManager(accountManager) }
		outline.numberingStyle = .legal
		let roman = numbers(outline)
		#expect([roman[0], roman[3], roman[8], roman[13], roman[18], roman[39]] == ["I.", "IV.", "IX.", "XIV.", "XIX.", "XL."])

		let (nested, nestedManager) = try await makeOutline(siblings(28, under: "Parent"))
		defer { deleteAccountManager(nestedManager) }
		nested.numberingStyle = .legal
		let letters = numbers(nested)
		#expect([letters[1], letters[26], letters[27], letters[28]] == ["A.", "Z.", "AA.", "AB."])
	}

	@Test("NM-006 Numbers follow the rows' positions: moving, inserting, deleting, and indenting renumber at once")
	func nm006() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- A
			- B
			- C
			""")
		defer { deleteAccountManager(accountManager) }
		outline.numberingStyle = .decimal
		let a = try outline.row(titled: "A")
		let b = try outline.row(titled: "B")
		let c = try outline.row(titled: "C")
		func shown() -> [String] { outline.rows.map { ($0.topic?.string ?? "") + " " + ($0.outlineNumbering ?? "-") } }
		#expect(shown() == ["A 1.", "B 2.", "C 3."])

		MoveRowDownCommand(actionName: "", undoManager: undoManager, delegate: self, outline: outline, rows: [a], rowStrings: nil).execute()
		#expect(shown() == ["B 1.", "A 2.", "C 3."])

		MoveRowRightCommand(actionName: "", undoManager: undoManager, delegate: self, outline: outline, rows: [c], rowStrings: nil).execute()
		#expect(shown() == ["B 1.", "A 2."])
		#expect(a.rows.map { ($0.topic?.string ?? "") + " " + ($0.outlineNumbering ?? "-") } == ["C 2.1."])

		DeleteRowCommand(actionName: "", undoManager: undoManager, delegate: self, outline: outline, rows: [b], currentRow: nil, rowStrings: nil, isInOutlineMode: true).execute()
		#expect(shown() == ["A 1."])
		#expect(c.outlineNumbering == "1.1.")
	}

	@Test("NM-007 Numbers count every sibling, so rows hidden by Hide Completed leave gaps in the numbers shown")
	func nm007() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- One
			- [x] Two
			- Three
			""")
		defer { deleteAccountManager(accountManager) }
		outline.numberingStyle = .simple
		#expect(numbers(outline) == ["1.", "2.", "3."])

		outline.isFilterOn = true
		_ = outline.rebuildShadowTable()

		#expect((outline.shadowTable ?? []).map { $0.topic?.string ?? "" } == ["One", "Three"])
		#expect(numbers(outline) == ["1.", "3."])
	}

}
