//
//  PersistenceExternalChangeBehaviors.swift
//  VinOutlineKitTests
//
//  PS-050 … PS-052: what an open outline does when its file is changed from elsewhere, such as another
//  process. Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
@testable import VinOutlineKit

// Serialized: these tests write files through file coordination, and when two of them do it at the same moment
// the notice that a file changed is sometimes never delivered to the other one's outline.
@Suite("Persistence: changes made elsewhere", .serialized)
final class PersistenceExternalChangeBehaviors: VOKTestCase {

	private let mine = """
		- Alpha
		- Bravo
		"""

	private let theirs = """
		- Their one
		  - Their child
		- Their two
		"""

	@Test("PS-050 A change to the file made elsewhere appears in the open outline when the outline has no unsaved edits")
	func ps050() async throws {
		let (outline, accountManager) = try await makeOutline(mine)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()
		let theirFile = try await anotherDevicesFile(theirs)

		let arrived = await writeAsAnotherDeviceUntilNoticed(theirFile, to: try rowsFileURL(for: outline), by: outline, firstRowBecomes: "Their one")
		#expect(arrived, "The change made elsewhere never appeared in the open outline.")
		expectOutline(outline, theirs)
	}

	@Test("PS-051 While the outline has unsaved edits, a change from elsewhere is not applied, and the user's version ends up on disk over it")
	func ps051() async throws {
		let (outline, accountManager) = try await makeOutline(mine)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()
		let theirFile = try await anotherDevicesFile(theirs)
		let url = try rowsFileURL(for: outline)
		let myFile = try Data(contentsOf: url)
		await confirmChangesAreNoticed(by: outline, at: url, probe: theirFile, probeTitle: "Their one", restore: myFile, restoreTitle: "Alpha")

		try typeIntoRow("Alpha", text: "Alpha mine", in: outline)
		writeAsAnotherDevice(theirFile, to: url)

		// Long enough for the change to show up if it were going to (PS-050 sees it in well under a second).
		try await Task.sleep(for: .seconds(2))
		expectOutline(outline, """
			- Alpha mine
			- Bravo
			""")

		await outline.save()
		#expect(try Data(contentsOf: url) != theirFile, "The other version was kept on disk, which isn't what happens today.")

		// What is on disk now is the user's version (written when the other device asked for the file, or by this
		// save); the other device's version is not kept anywhere.
		try await reopen(outline)
		expectOutline(outline, """
			- Alpha mine
			- Bravo
			""")
		#expect(try !accountFolderContains(theirFile, for: outline), "A copy of the other device's version was kept, which isn't what happens today.")
	}

	@Test("PS-052 A file that was only partly written elsewhere is not loaded as if it were complete: the open outline keeps its rows, and the next edit saves it properly")
	func ps052() async throws {
		let (outline, accountManager) = try await makeOutline(mine)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()
		let theirFile = try await anotherDevicesFile(theirs)
		let url = try rowsFileURL(for: outline)
		let myFile = try Data(contentsOf: url)
		await confirmChangesAreNoticed(by: outline, at: url, probe: theirFile, probeTitle: "Their one", restore: myFile, restoreTitle: "Alpha")

		writeAsAnotherDevice(Data(theirFile.prefix(theirFile.count / 2)), to: url)

		// The app is told about the change in the background, and that notice isn't reliably delivered while other
		// tests run. Give it time, then have the app read the file now, so that it has certainly read the partial file.
		try await Task.sleep(for: .seconds(2))
		outline.rowsFile?.load()
		expectOutline(outline, mine)

		// The next edit writes a good file over the partial one.
		try typeIntoRow("Alpha", text: "Alpha again", in: outline)
		await outline.save()
		try await reopen(outline)
		expectOutline(outline, """
			- Alpha again
			- Bravo
			""")
	}

}
