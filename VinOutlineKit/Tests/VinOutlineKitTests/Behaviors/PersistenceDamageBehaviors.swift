//
//  PersistenceDamageBehaviors.swift
//  VinOutlineKitTests
//
//  PS-040 … PS-044: what happens when the saved data is damaged, or a save fails.
//  Damage is done from outside (garbage bytes, a cut-short copy, a read-only file, a missing file), so
//  nothing here depends on the file's format. Sentences live in planning/behaviors/BEHAVIORS.md.
//

import CryptoKit
import Foundation
import Testing
@testable import VinOutlineKit

@Suite("Persistence: damaged data and failed saves")
final class PersistenceDamageBehaviors: VOKTestCase {

	/// What the user was shown. Zavala reports problems to its error handler.
	private var reportedErrors = [String]()

	override func presentError(_ error: any Error, title: String) {
		reportedErrors.append("\(title): \(error.localizedDescription)")
	}

	private let start = """
		- Alpha
		- Bravo
		- Charlie
		"""

	@Test("PS-040 A rows file that can't be read is not silently replaced by an empty outline: the user is told, and the file is kept")
	func ps040() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()

		let unreadable = Data("not an outline".utf8)
		try await dropFromMemory(outline)
		try unreadable.write(to: rowsFileURL(for: outline))
		outline.load()
		outline.prepareForViewing()

		// Control: the damaged file is what is on disk now, and the helper can find it.
		#expect(try accountFolderContains(unreadable, for: outline))

		#expect(!reportedErrors.isEmpty, "Zavala loaded an outline from a file it could not read and told the user nothing.")

		// The user sees an empty outline and starts typing, which saves over the file.
		addEmptyRow(to: outline)
		await outline.save()
		#expect(try accountFolderContains(unreadable, for: outline), "The unreadable file was overwritten and no copy of it was kept.")
	}

	@Test("PS-041 A rows file that was cut short, as after a crash in the middle of a write, is treated the same as one that can't be read")
	func ps041() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()

		let url = try rowsFileURL(for: outline)
		let whole = try Data(contentsOf: url)
		let cutShort = whole.prefix(whole.count / 2)
		try await dropFromMemory(outline)
		try cutShort.write(to: url)
		outline.load()
		outline.prepareForViewing()

		#expect(try accountFolderContains(Data(cutShort), for: outline))

		#expect(!reportedErrors.isEmpty, "Zavala loaded an outline from a cut-short file and told the user nothing.")

		addEmptyRow(to: outline)
		await outline.save()
		#expect(try accountFolderContains(Data(cutShort), for: outline), "The cut-short file was overwritten and no copy of it was kept.")
	}

	@Test("PS-042 A save that fails leaves the previous copy alone, and the edit is tried again later instead of being forgotten")
	func ps042() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()

		// A read-only account folder stands in for any write error (full disk, lost permissions). Saves are atomic, a
		// new file renamed over the old one, so making only the file read-only wouldn't stop them; the folder must be.
		let url = try rowsFileURL(for: outline)
		let folder = url.deletingLastPathComponent()
		let previous = try Data(contentsOf: url)
		try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
		defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
		try typeIntoRow("Alpha", text: "Alpha!", in: outline)
		await outline.save()
		// Control: the write really was refused, and the previous copy is as it was.
		#expect(try Data(contentsOf: url) == previous)

		// The problem goes away, and the app saves again, as it does when the user keeps working or closes the outline.
		try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
		await outline.save()

		// Closing the outline writes nothing more if the app already believes it saved, so this reads what is on disk.
		try await reopen(outline)
		expectOutline(outline, """
			- Alpha!
			- Bravo
			- Charlie
			""")
	}

	@Test("PS-043 A save that can't build its data writes nothing, not even the unencrypted rows, and the edit is written once the outline can be saved again")
	func ps043() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()
		await lock(outline)
		let workingService = try #require(outline.encryptionService)

		// A key of the wrong size makes encrypting throw, as a damaged key would; no write is even attempted.
		let url = try rowsFileURL(for: outline)
		let previous = try Data(contentsOf: url)
		outline.encryptionService = OutlineEncryptionService(key: SymmetricKey(data: Data([1, 2, 3])))
		try typeIntoRow("Alpha", text: "Alpha!", in: outline)
		await outline.save()
		// Control: the save really failed, and the previous copy is as it was.
		#expect(try Data(contentsOf: url) == previous)

		// The problem goes away, and the app saves again, as it does when the user keeps working or closes the outline.
		outline.encryptionService = workingService
		await outline.save()

		try await reopen(outline)
		expectOutline(outline, """
			- Alpha!
			- Bravo
			- Charlie
			""")
	}

	@Test("PS-044 An outline whose rows file is missing opens as an empty outline and can be used")
	func ps044() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()

		try await dropFromMemory(outline)
		try FileManager.default.removeItem(at: rowsFileURL(for: outline))
		outline.load()
		outline.prepareForViewing()

		expectOutline(outline, "")
		addEmptyRow(to: outline)
		expectOutline(outline, "-")
	}

	@Test("PS-045 An images file that can't be read is treated the same as PS-040: the user is told, and the file is kept")
	func ps045() async throws {
		let (outline, accountManager) = try await makeOutline(start)
		defer { deleteAccountManager(accountManager) }
		_ = try attachImage(Data((0..<64).map { UInt8($0) }), toRowTitled: "Alpha", in: outline)
		await outline.forceSave()

		let unreadable = Data("not an images file".utf8)
		try await dropFromMemory(outline)
		try unreadable.write(to: imagesFileURL(for: outline))
		outline.load()
		outline.prepareForViewing()

		#expect(!reportedErrors.isEmpty, "Zavala loaded an outline from an images file it could not read and told the user nothing.")

		// The user adds a picture, which saves the images file.
		let newPicture = Data((64..<128).map { UInt8($0) })
		_ = try attachImage(newPicture, toRowTitled: "Bravo", in: outline)
		await outline.save()
		#expect(try accountFolderContains(unreadable, for: outline), "The unreadable images file was overwritten and no copy of it was kept.")

		// Control: with a copy kept, the outline is saved as usual.
		try await reopen(outline)
		// A row that holds a picture has the picture's placeholder character at the start of its text.
		#expect(try imageData(in: outline, rowTitled: "\u{FFFC}Bravo") == [newPicture])
	}

}
