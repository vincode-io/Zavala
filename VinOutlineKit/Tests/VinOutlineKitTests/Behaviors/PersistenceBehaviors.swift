//
//  PersistenceBehaviors.swift
//  VinOutlineKitTests
//
//  PS-001 … PS-003, PS-020, PS-021, PS-026: what a saved outline looks like after it is closed and opened again.
//  A test never opens the file. It saves, drops the outline's rows from memory, loads it again, and compares.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit

@Suite("Persistence: reopening what was saved")
final class PersistenceBehaviors: VOKTestCase {

	// MARK: Reopening

	@Test("PS-001 A saved outline reopens with the same rows, in the same order and nesting, with the same text")
	func ps001() async throws {
		let start = """
			- Alpha
			  - Alpha one
			  - Alpha two
			    - Alpha two deep
			- Bravo
			- Charlie
			  - Charlie one
			"""
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }

		// The fixture sets collapse state directly, which doesn't mark the outline as changed, so write it explicitly.
		await outline.forceSave()
		try await reopen(outline)

		expectOutline(outline, start)
	}

	@Test("PS-002 Row notes, completion, and collapsed state reopen as they were")
	func ps002() async throws {
		let start = """
			- Alpha
			  > A note on Alpha
			  > with a second line
			  - [x] Alpha done
			- (+) Bravo
			  - Bravo hidden
			    > A note on a hidden row
			- [x] (+) Charlie
			  - [x] Charlie one
			- Delta
			"""
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }

		// The fixture sets collapse state directly, which doesn't mark the outline as changed, so write it explicitly.
		await outline.forceSave()
		try await reopen(outline)

		expectOutline(outline, start)
	}

	@Test("PS-003 Bold, italic, and links in row text reopen as typed")
	func ps003() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			- Bravo
			- Charlie
			""")
		defer { deleteAccountManager(accountManager) }
		let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.preferredFont(forTextStyle: .body)]
		let formatted = [
			"Alpha": "**Alpha** bold",
			"Bravo": "_Bravo_ italic",
			"Charlie": "see [the docs](https://example.com/docs) now"
		]
		for (title, markdown) in formatted {
			let row = try outline.row(titled: title)
			row.topic = NSMutableAttributedString(markdownRepresentation: markdown, attributes: attributes)
		}
		await outline.forceSave()
		let before = outline.rows.map { $0.topic?.markdownRepresentation ?? "" }
		#expect(before == ["**Alpha** bold", "_Bravo_ italic", "see [the docs](https://example.com/docs) now"])

		try await reopen(outline)

		#expect(outline.rows.map { $0.topic?.markdownRepresentation ?? "" } == before)
	}

	// MARK: Saving

	@Test("PS-020 An edit followed by save() is there after reopening")
	func ps020() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			- Bravo
			""")
		defer { deleteAccountManager(accountManager) }

		try typeIntoRow("Alpha", text: "Alpha!", in: outline)
		await outline.save()

		// Closing an outline also saves it if it is marked as changed, which would hide a save() that wrote nothing.
		// Changing the text directly doesn't mark the outline as changed, so closing writes nothing, and what comes
		// back from disk can only have been written by save().
		try outline.row(titled: "Alpha!").topic = NSMutableAttributedString(string: "Not saved")
		try await reopen(outline)

		expectOutline(outline, """
			- Alpha!
			- Bravo
			""")
	}

	@Test("PS-021 An edit followed by closing the outline is there after reopening, even though save() was never called")
	func ps021() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			- Bravo
			""")
		defer { deleteAccountManager(accountManager) }

		try typeIntoRow("Bravo", text: "Bravo!", in: outline)
		try await reopen(outline)

		expectOutline(outline, """
			- Alpha
			- Bravo!
			""")
	}

	@Test("PS-026 An outline open in two places is not unloaded when one place closes it, and the last close saves it")
	func ps026() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			- Bravo
			""")
		defer { deleteAccountManager(accountManager) }

		// A second window opens the same outline, then closes it again.
		outline.load()
		await outline.unload()
		expectOutline(outline, """
			- Alpha
			- Bravo
			""")

		// The first window is still working with it.
		try typeIntoRow("Alpha", text: "Alpha!", in: outline)

		// Everyone closes. The edit must have been saved on the way out.
		try await reopen(outline)
		expectOutline(outline, """
			- Alpha!
			- Bravo
			""")
	}

}
