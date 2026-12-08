//
//  VOKTestCase+Persistence.swift
//  VinOutlineKitTests
//
//  Helpers for the PS behaviors: drop an outline from memory, open it again from disk, and damage its file.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit

extension VOKTestCase {

	/// Closes the outline everywhere until its rows are gone from memory. Fails if they could not be dropped,
	/// because then nothing that comes back later was read from disk.
	@MainActor
	func dropFromMemory(_ outline: Outline, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		for _ in 0..<5 where !outline.rows.isEmpty {
			await outline.unload()
		}
		try #require(outline.rows.isEmpty, "The outline's rows were still in memory, so nothing was reloaded from disk.", sourceLocation: sourceLocation)
	}

	/// Drops the outline from memory, then opens it once. The rows that come back were read from disk.
	@MainActor
	func reopen(_ outline: Outline, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		try await dropFromMemory(outline, sourceLocation: sourceLocation)
		outline.load()
		outline.prepareForViewing()
	}

	/// Replaces a row's text the way typing does, so the outline is marked as changed.
	@MainActor
	func typeIntoRow(_ title: String, text: String, in outline: Outline) throws {
		let row = try outline.row(titled: title)
		let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.preferredFont(forTextStyle: .body)]
		let strings = RowStrings.topic(NSMutableAttributedString(string: text, attributes: attributes))
		TextChangedCommand(actionName: "Typing", undoManager: undoManager, delegate: self, outline: outline,
						   row: row, rowStrings: strings, isInNotes: false, selection: NSRange(location: text.count, length: 0)).execute()
	}

	/// Adds a new empty last row, the way pressing Return at the end does, so the outline is marked as changed.
	@MainActor
	func addEmptyRow(to outline: Outline) {
		CreateRowAfterCommand(actionName: "New Row", undoManager: undoManager, delegate: self, outline: outline,
							  afterRow: outline.rows.last, rowStrings: nil, childRowIndent: false).execute()
	}

	/// Where the outline's rows are stored. Tests use this only to damage, replace, or remove the file; they never
	/// read it, and never depend on what is inside it.
	@MainActor
	func rowsFileURL(for outline: Outline) throws -> URL {
		let account = try #require(outline.account)
		return account.folder.appendingPathComponent("\(outline.id.documentUUID).plist")
	}

	/// Where the outline's images are stored. Like `rowsFileURL(for:)`, used only to damage, replace, or remove the file.
	@MainActor
	func imagesFileURL(for outline: Outline) throws -> URL {
		let account = try #require(outline.account)
		return account.folder.appendingPathComponent("\(outline.id.documentUUID)_images.plist")
	}

	/// True if any file in the outline's account folder holds exactly these bytes. That is what "kept for recovery" means.
	@MainActor
	func accountFolderContains(_ bytes: Data, for outline: Outline) throws -> Bool {
		let account = try #require(outline.account)
		let urls = try FileManager.default.contentsOfDirectory(at: account.folder, includingPropertiesForKeys: nil)
		return urls.contains { (try? Data(contentsOf: $0)) == bytes }
	}

	/// Quits the app and starts it again on the same folder: everything is written out, then a new account manager
	/// reads the folder. Use the returned manager from then on (and delete only that one at the end).
	@MainActor
	func restart(_ accountManager: AccountManager) async -> AccountManager {
		await accountManager.suspend()
		return AccountManager(accountsFolderPath: accountManager.accountsFolder.path, errorHandler: self)
	}

	/// The outline with this id in the account, opened for use, as the app does when the user picks it.
	@MainActor
	func openOutline(_ id: EntityID, in accountManager: AccountManager, sourceLocation: SourceLocation = #_sourceLocation) throws -> Outline {
		let outline = try #require(accountManager.localAccount?.findDocument(id)?.outline, "The outline is not in the account.", sourceLocation: sourceLocation)
		outline.load()
		outline.prepareForViewing()
		return outline
	}

	/// What a fresh copy of the app would show if it opened the file as it is on disk right now. The bytes are loaded
	/// into a throwaway outline in another account, so this reads the file through Zavala's own loading and never
	/// depends on the format, and it doesn't make the outline under test save anything.
	@MainActor
	func savedContents(of outline: Outline, sourceLocation: SourceLocation = #_sourceLocation) async throws -> String {
		let bytes = try Data(contentsOf: rowsFileURL(for: outline))
		let (probe, probeAccountManager) = try await makeOutline("- probe")
		defer { deleteAccountManager(probeAccountManager) }
		await probe.forceSave()
		try await dropFromMemory(probe, sourceLocation: sourceLocation)
		try bytes.write(to: rowsFileURL(for: probe))
		probe.load()
		probe.prepareForViewing()
		return OutlineSnapshot.render(OutlineSnapshot.nodes(from: probe))
	}

}
