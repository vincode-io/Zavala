//
//  PersistenceLockBehaviors.swift
//  VinOutlineKitTests
//
//  PS-030 … PS-032: locked outlines survive being saved and opened again.
//  Locking follows the app's own steps (see VOKTestCase+Locking). Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
@testable import VinOutlineKit

@Suite("Persistence: locked outlines")
final class PersistenceLockBehaviors: VOKTestCase {

	private let start = """
		- Zebra secret
		  > A note on the first row
		  - [x] Quagga done
		- (+) Okapi
		  - Hidden okapi child
		"""

	/// A row that holds a picture has the picture's placeholder character at the start of its text.
	private var startWithPicture: String {
		start.replacingOccurrences(of: "(+) Okapi", with: "(+) \u{FFFC}Okapi")
	}

	@Test("PS-030 A locked outline reopens with all its rows, notes, and images intact once unlocked")
	func ps030() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		let picture = Data((0..<64).map { UInt8($0) })
		_ = try attachImage(picture, toRowTitled: "Okapi", in: outline)
		await outline.forceSave()

		// Control: before the lock, the file holds the row text where this check can see it.
		#expect(try fileContains("Zebra secret", for: outline), "The check for readable text can't see text in an unlocked file.")

		await lock(outline)
		#expect(outline.isLocked == true)
		#expect(try !fileContains("Zebra secret", for: outline), "The outline was locked but its text is still readable in the file.")

		try await reopen(outline)

		#expect(outline.isLocked == true)
		expectOutline(outline, startWithPicture)
		#expect(try imageData(in: outline, rowTitled: "\u{FFFC}Okapi") == [picture])
	}

	@Test("PS-031 Adding a lock, and then removing it, keeps every row and note")
	func ps031() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		let picture = Data((0..<64).map { UInt8($0) })
		_ = try attachImage(picture, toRowTitled: "Okapi", in: outline)
		await outline.forceSave()

		await lock(outline)
		try await reopen(outline)
		expectOutline(outline, startWithPicture)

		await removeLock(outline)
		#expect(outline.isLocked != true)
		#expect(try fileContains("Zebra secret", for: outline), "The lock was removed but the file is still unreadable.")

		try await reopen(outline)

		#expect(outline.isLocked != true)
		expectOutline(outline, startWithPicture)
		#expect(try imageData(in: outline, rowTitled: "\u{FFFC}Okapi") == [picture])
	}

	@Test("PS-032 A locked outline whose key can't be fetched does not lose its rows: they come back once the key does, even if a save happened in between")
	func ps032() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		await lock(outline)

		// The key can't be fetched (for example the outline arrived on this device before the keychain's key did).
		// Each open below is closed again with a matching unload(): with no rows in memory, dropFromMemory() would do nothing.
		try await dropFromMemory(outline)
		TestLockKeys.shared.makeUnavailable(outline.id)
		outline.load()
		outline.prepareForViewing()
		#expect(outline.encryptionService == nil, "Control: the key really was unavailable.")
		#expect(outline.rows.isEmpty, "Control: without the key the rows can't be read.")
		await outline.unload()

		// Just opening it and putting the key back must bring everything back.
		TestLockKeys.shared.makeAvailable(outline.id)
		outline.load()
		outline.prepareForViewing()
		expectOutline(outline, start)

		// The same, when something saves the outline while the key is missing (for example a change arriving from iCloud).
		try await dropFromMemory(outline)
		TestLockKeys.shared.makeUnavailable(outline.id)
		outline.load()
		outline.prepareForViewing()
		#expect(outline.rows.isEmpty, "Control: without the key the rows can't be read.")
		await outline.forceSave()
		await outline.unload()
		TestLockKeys.shared.makeAvailable(outline.id)
		outline.load()
		outline.prepareForViewing()
		expectOutline(outline, start)
	}

	@Test("PS-033 A locked outline whose key can't be fetched does not lose its images when it is saved in the meantime")
	func ps033() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		let picture = Data((0..<64).map { UInt8($0) })
		_ = try attachImage(picture, toRowTitled: "Okapi", in: outline)
		await lock(outline)

		try await dropFromMemory(outline)
		TestLockKeys.shared.makeUnavailable(outline.id)
		outline.load()
		outline.prepareForViewing()
		#expect(outline.images?.isEmpty ?? true, "Control: without the key the images can't be read.")

		// With no images in memory, a save used to delete the images file.
		await outline.forceSave()
		await outline.unload()
		#expect(FileManager.default.fileExists(atPath: try imagesFileURL(for: outline).path(percentEncoded: false)),
				"A save while the key was missing deleted the images file.")

		TestLockKeys.shared.makeAvailable(outline.id)
		outline.load()
		outline.prepareForViewing()
		#expect(try imageData(in: outline, rowTitled: "\u{FFFC}Okapi") == [picture])
	}

}

// MARK: Helpers

private extension PersistenceLockBehaviors {

	/// True if the outline's rows file contains this text as plain bytes. Used only to check that a lock took effect.
	@MainActor
	func fileContains(_ text: String, for outline: Outline) throws -> Bool {
		let bytes = try Data(contentsOf: rowsFileURL(for: outline))
		return bytes.range(of: Data(text.utf8)) != nil
	}

}
