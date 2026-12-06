//
//  PersistenceEditsKeptBehaviors.swift
//  VinOutlineKitTests
//
//  PS-022, PS-023, PS-024, PS-027: when an edit reaches the disk.
//  These read the file as it is on disk (savedContents), without closing the outline, because closing it
//  would save it too and hide a save that didn't happen. Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
@testable import VinOutlineKit

@Suite("Persistence: when edits reach the disk")
final class PersistenceEditsKeptBehaviors: VOKTestCase {

	private let start = """
		- Alpha
		- Bravo
		"""

	private let edited = """
		- Alpha!
		- Bravo
		"""

	@Test("PS-022 An edit followed by suspend() (the app goes to the background) is on disk right away")
	func ps022() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()
		let url = try rowsFileURL(for: outline)
		let before = try Data(contentsOf: url)

		// The outline alone: suspend() has to write it. The automatic save is five seconds away, so a change
		// to the file within two seconds was made by suspend().
		try typeIntoRow("Alpha", text: "Alpha!", in: outline)
		outline.suspend()
		let written = await waitUntil(timeout: .seconds(2)) { (try? Data(contentsOf: url)) != before }
		#expect(written, "suspend() did not write the edit.")
		#expect(try await savedContents(of: outline) == (try OutlineSnapshot.normalize(edited)))
		outline.resume()

		// The whole app: suspending the account writes the edits of the outlines in use.
		let second = """
			- Alpha!
			- Bravo again
			"""
		try typeIntoRow("Bravo", text: "Bravo again", in: outline)
		await accountManager.suspend()
		#expect(try await savedContents(of: outline) == (try OutlineSnapshot.normalize(second)))
	}

	@Test("PS-023 An edit left alone is saved without any action from the user")
	func ps023() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()
		let url = try rowsFileURL(for: outline)
		let before = try Data(contentsOf: url)

		try typeIntoRow("Alpha", text: "Alpha!", in: outline)

		// The app saves a few seconds after the last edit. The wait is generous so a slow machine doesn't fail it.
		let written = await waitUntil(timeout: .seconds(20)) { (try? Data(contentsOf: url)) != before }
		#expect(written, "The edit was never saved on its own.")
		#expect(try await savedContents(of: outline) == (try OutlineSnapshot.normalize(edited)))
	}

	@Test("PS-024 Undo and Redo changes are saved like any other edit")
	func ps024() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()

		try typeIntoRow("Alpha", text: "Alpha!", in: outline)
		await outline.save()
		#expect(try await savedContents(of: outline) == (try OutlineSnapshot.normalize(edited)), "Control: the typing was saved.")

		undoManager.undo()
		await outline.save()
		#expect(try await savedContents(of: outline) == (try OutlineSnapshot.normalize(start)), "The undo was not saved.")

		undoManager.redo()
		await outline.save()
		#expect(try await savedContents(of: outline) == (try OutlineSnapshot.normalize(edited)), "The redo was not saved.")
	}

	@Test("PS-027 forceSave() writes the outline even when nothing marked it as changed")
	func ps027() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()

		// Changing the text directly doesn't mark the outline as changed.
		try outline.row(titled: "Alpha").topic = NSMutableAttributedString(string: "Alpha quietly")
		await outline.save()
		#expect(try await savedContents(of: outline) == (try OutlineSnapshot.normalize(start)), "Control: save() writes nothing when nothing is marked as changed.")

		await outline.forceSave()
		#expect(try await savedContents(of: outline) == (try OutlineSnapshot.normalize("""
			- Alpha quietly
			- Bravo
			""")))
	}

}
