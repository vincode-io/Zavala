//
//  SyncSendBehaviors.swift
//  VinOutlineKitTests
//
//  SY-005, SY-006, SY-020, SY-022 … SY-024, SY-027: what a device queues to send, and what it would send.
//  The iCloud account has a `CloudKitManager` built without a CKContainer (`CloudKitManager.containerProvider`),
//  so edits queue to disk exactly as in the app and nothing is ever sent. What would be sent is read from the
//  manager's staging step, which turns the queue into the models to save and the records to delete.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import CloudKit
import Foundation
import Testing
import UIKit
import VinCloudKit
@testable import VinOutlineKit

@Suite("Sync: sending local edits")
final class SyncSendBehaviors: VOKTestCase {

	private let start = """
		- Alpha
		- Bravo
		- Charlie
		  - Charlie child
		"""

	/// A picture as the editor puts one in a row's text.
	private func pictureText(_ text: String) -> NSAttributedString {
		let picture = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
			UIColor.red.setFill()
			context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
		}
		let attachment = ImageTextAttachment(data: picture.pngData(), ofType: "public.png")
		attachment.imageUUID = UUID().uuidString
		attachment.image = picture
		let result = NSMutableAttributedString(string: text)
		result.append(NSAttributedString(attachment: attachment))
		return result
	}

	@Test("SY-005 A document created, imported, or duplicated in the iCloud account is queued for upload at once, with its rows")
	func sy005() async throws {
		let (outline, account, manager, accountManager) = try await makeManagedCloudKitOutline("- Alpha\n- Bravo", clearQueue: false)
		defer { deleteAccountManager(accountManager) }

		// Imported: the fixture itself.
		#expect(describe(await settledQueue(manager), in: outline) == ["document", "row: Alpha", "row: Bravo"])

		await clearQueue(manager, accountManager)
		let created = try #require(account.createOutline(title: "Created").outline)
		#expect(describe(await settledQueue(manager), in: created) == ["document"], "a new, empty outline queues just itself")

		await clearQueue(manager, accountManager)
		let copy = outline.duplicate(account: account)
		account.createDocument(.outline(copy))
		copy.load()
		#expect(describe(await settledQueue(manager), in: copy) == ["document", "row: Alpha", "row: Bravo"], "a duplicate queues itself and every row")
	}

	@Test("SY-006 Removing the iCloud account removes everything it kept, so turning it on again starts from nothing: no queued updates and no change token")
	func sy006() async throws {
		let (outline, account, manager, accountManager) = try await makeManagedCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }

		try typeIntoRow("Alpha", text: "Alpha edited", in: outline)
		account.sharedDatabaseChangeToken = Data("a token".utf8)
		#expect(!(await settledQueue(manager)).isEmpty, "something is waiting to be sent")
		let folder = accountManager.cloudKitAccountFolder
		#expect(FileManager.default.fileExists(atPath: folder.path))

		accountManager.deleteCloudKitAccount()
		#expect(accountManager.cloudKitAccount == nil, "the account is gone")
		#expect(!FileManager.default.fileExists(atPath: folder.path), "and its folder, with the queue and the account's own file")

		// Turned on again: a new account, as `createCloudKitAccount()` makes it (minus the first sync).
		try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		let again = Account(accountManager: accountManager, accountType: .cloudKit)
		accountManager.accountsDictionary[AccountType.cloudKit.rawValue] = again
		again.initializeCloudKit(errorHandler: self)
		#expect(again.sharedDatabaseChangeToken == nil, "no change token, so the first sync fetches everything")
		#expect((await settledQueue(try #require(again.cloudKitManager))).isEmpty, "and nothing queued")
	}

	@Test("SY-020 A local change to an outline queues an update for just the pieces that changed")
	func sy020() async throws {
		let (outline, account, manager, accountManager) = try await makeManagedCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }

		func expectQueue(_ expected: [String], after what: String, sourceLocation: SourceLocation = #_sourceLocation) async {
			let queued = describe(await settledQueue(manager), in: outline)
			#expect(queued == expected.sorted(), "after \(what)", sourceLocation: sourceLocation)
			await clearQueue(manager, accountManager)
		}

		outline.update(title: "A new title")
		await expectQueue(["document"], after: "changing the title")

		outline.update(ownerName: "Someone")
		await expectQueue(["document"], after: "changing the owner")

		let tag = try #require(account.createTag(name: "queued"))
		outline.createTag(tag)
		await expectQueue(["document"], after: "adding a tag")

		outline.update(defaults: Outline.Defaults(ownerName: nil, ownerEmail: nil, ownerURL: nil, numberingStyle: .simple,
												  automaticallyCreateLinks: false, automaticallyChangeLinkTitles: false,
												  checkSpellingWhileTyping: true, correctSpellingAutomatically: true))
		await expectQueue(["document"], after: "changing the numbering style and link settings")

		try typeIntoRow("Alpha", text: "Alpha edited", in: outline)
		await expectQueue(["document", "row: Alpha edited"], after: "editing one row's text: only that row and the document")

		addEmptyRow(to: outline)
		await expectQueue(["document", "row: "], after: "adding a row")

		let bravo = try outline.row(titled: "Bravo")
		bravo.topic = pictureText("Bravo ")
		let queued = describe(await settledQueue(manager), in: outline)
		#expect(queued.contains { $0.hasPrefix("row: Bravo") }, "after adding a picture, its row is queued")
		#expect(queued.contains { $0.hasPrefix("image: ") }, "and so is the picture: \(queued)")
		#expect(!queued.contains("row: Alpha edited") && !queued.contains("row: Charlie"), "but not the other rows")
		await clearQueue(manager, accountManager)

		// Locking changes how every row's text is written, so every row goes with it.
		await lock(outline)
		let lockQueued = describe(await settledQueue(manager), in: outline)
		#expect(lockQueued.contains("document"))
		#expect(lockQueued.filter { $0.hasPrefix("row: ") }.count == outline.allRows.count, "locking queues every row: \(lockQueued)")
	}

	@Test("SY-022 Queued updates are kept on disk, so a device that is quit and started again still sends them")
	func sy022() async throws {
		let (outline, account, manager, accountManager) = try await makeManagedCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }

		try typeIntoRow("Bravo", text: "Bravo edited", in: outline)
		let before = describe(await settledQueue(manager), in: outline)
		#expect(before == ["document", "row: Bravo edited"])

		// A new manager on the same folder, as after a relaunch.
		account.initializeCloudKit(errorHandler: self)
		let restarted = try #require(account.cloudKitManager)
		#expect(restarted !== manager)
		#expect(describe(Array(await restarted.loadRequests()), in: outline) == before, "the new manager finds the same queue")
	}

	@Test("SY-023 Several queued updates for the same row are sent as one save of the row as it is now")
	func sy023() async throws {
		let (outline, _, manager, accountManager) = try await makeManagedCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }

		try typeIntoRow("Alpha", text: "Alpha once", in: outline)
		try typeIntoRow("Alpha once", text: "Alpha twice", in: outline)
		try typeIntoRow("Alpha twice", text: "Alpha thrice", in: outline)
		let requests = await settledQueue(manager)
		#expect(describe(requests, in: outline) == ["document", "row: Alpha thrice"], "three edits are one request for the row")

		let (loaded, modifications) = manager.loadDocumentsAndStageModifications(requests: .init(requests))
		defer { for document in loaded { Task { await document.unload() } } }
		let saves = modifications.values.flatMap { $0.0 }
		let rows = saves.compactMap { $0 as? Row }
		#expect(rows.count == 1, "one save for the row")
		let record = try #require(rows.first?.buildRecord())
		#expect((record[Row.CloudKitRecord.Fields.topicData] as? Data)?.toAttributedString()?.string == "Alpha thrice", "and it carries the latest text")
		#expect(saves.contains { $0 is Outline }, "the document is saved once, too")
		#expect(modifications.values.flatMap { $0.1 }.isEmpty, "and nothing is deleted")
	}

	@Test("SY-024 A queued update for a row, picture, or document that no longer exists is sent as a delete; rows and pictures go with their document or row")
	func sy024() async throws {
		let (outline, account, manager, accountManager) = try await makeManagedCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }

		func stage() async -> (saves: [VCKModel], deletes: [String]) {
			let requests = await settledQueue(manager)
			let (loaded, modifications) = manager.loadDocumentsAndStageModifications(requests: .init(requests))
			Task { for document in loaded { await document.unload() } }
			await clearQueue(manager, accountManager)
			return (modifications.values.flatMap { $0.0 }, modifications.values.flatMap { $0.1 }.map(\.recordName))
		}

		// A row.
		let bravo = try outline.row(titled: "Bravo")
		let bravoRecordName = bravo.entityID.description
		outline.deleteRows([bravo])
		var staged = await stage()
		#expect(staged.deletes == [bravoRecordName], "a deleted row is sent as a delete")
		#expect(!staged.saves.contains { ($0 as? Row)?.entityID.description == bravoRecordName }, "and not as a save")

		// Its children are not deleted one by one: each row's record points at its parent, and the server deletes with it.
		let charlie = try outline.row(titled: "Charlie")
		let child = try #require(charlie.rows.first)
		outline.deleteRows([charlie])
		staged = await stage()
		#expect(staged.deletes == [charlie.entityID.description], "only the parent row is deleted explicitly")
		let childRecord = try #require(child.buildRecord())
		let parentReference = try #require(childRecord[Row.CloudKitRecord.Fields.outline] as? CKRecord.Reference)
		#expect(parentReference.action == .deleteSelf, "a row's record is deleted by the server when its parent's is")

		// A picture whose row is still there.
		let alpha = try outline.row(titled: "Alpha")
		alpha.topic = pictureText("Alpha ")
		await clearQueue(manager, accountManager)
		let picture = try #require(alpha.images?.first, "the picture was created")
		alpha.topic = NSAttributedString(string: "Alpha")
		staged = await stage()
		#expect(staged.deletes == [picture.id.description], "a deleted picture is sent as a delete: \(staged.deletes)")

		// A document.
		let doomed = try #require(account.createOutline(title: "Doomed").outline)
		await clearQueue(manager, accountManager)
		let doomedID = doomed.id.description
		account.deleteDocument(.outline(doomed))
		staged = await stage()
		#expect(staged.deletes == [doomedID], "a deleted document is sent as one delete, which takes its rows and pictures")
	}

	@Test("SY-027 The text and notes of a locked outline's rows are encrypted in what is sent")
	func sy027() async throws {
		let (outline, _, manager, accountManager) = try await makeManagedCloudKitOutline("- Zebra secret\n  > a secret note")
		defer { deleteAccountManager(accountManager) }
		await lock(outline)
		let requests = await settledQueue(manager)
		let (loaded, modifications) = manager.loadDocumentsAndStageModifications(requests: .init(requests))
		defer { for document in loaded { Task { await document.unload() } } }

		let row = try #require(modifications.values.flatMap { $0.0 }.compactMap { $0 as? Row }.first)
		let record = try #require(row.buildRecord())
		let sentTopic = try #require(record[Row.CloudKitRecord.Fields.topicData] as? Data)
		let sentNote = try #require(record[Row.CloudKitRecord.Fields.noteData] as? Data)
		#expect(sentTopic.toAttributedString()?.string != "Zebra secret", "the text isn't sent as written")
		#expect(sentNote.toAttributedString()?.string != "a secret note", "nor is the note")
		#expect(!String(decoding: sentTopic, as: UTF8.self).contains("Zebra"), "the bytes don't hold the text")

		// It is the real thing, not scrambled: the outline's key reads it back.
		let service = try #require(outline.encryptionService)
		let plainTopic = try #require(try service.decrypt(sentTopic))
		#expect(plainTopic.toAttributedString()?.string == "Zebra secret")
	}

	@Test("SY-026 If the send fails, all requests that were taken for it are put back in the queue; if it partly succeeds, only the unsent ones are")
	func sy026() async throws {
		let (outline, _, manager, accountManager) = try await makeManagedCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }
		let folder = accountManager.cloudKitAccountFolder

		try typeIntoRow("Alpha", text: "Alpha edited", in: outline)
		try typeIntoRow("Bravo", text: "Bravo edited", in: outline)
		_ = await settledQueue(manager)

		// Failed: everything taken goes back.
		let taken = try #require(CloudKitActionRequest.beginSending(cloudKitAccountFolder: folder))
		CloudKitActionRequest.endSending(cloudKitAccountFolder: folder, leftOverRequests: taken)
		#expect(describe(Array(await manager.loadRequests()), in: outline) == ["document", "row: Alpha edited", "row: Bravo edited"])

		// Partly sent: only what is left over goes back.
		let retaken = try #require(CloudKitActionRequest.beginSending(cloudKitAccountFolder: folder))
		let unsent = retaken.filter { describe([$0], in: outline) == ["row: Bravo edited"] }
		CloudKitActionRequest.endSending(cloudKitAccountFolder: folder, leftOverRequests: unsent)
		#expect(describe(Array(await manager.loadRequests()), in: outline) == ["row: Bravo edited"])
	}

	@Test("SY-028 Requests taken for a send stay on disk until the send finishes, so a device stopped mid-send sends them again; an edit made during a send is sent after it")
	func sy028() async throws {
		let (outline, account, manager, accountManager) = try await makeManagedCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }
		let folder = accountManager.cloudKitAccountFolder

		try typeIntoRow("Alpha", text: "Alpha edited", in: outline)
		_ = await settledQueue(manager)
		let taken = try #require(CloudKitActionRequest.beginSending(cloudKitAccountFolder: folder))
		#expect(describe(Array(taken), in: outline) == ["document", "row: Alpha edited"])

		// Stopped mid-send: a new manager on the same folder, as after a relaunch, still has the requests.
		account.initializeCloudKit(errorHandler: self)
		let restarted = try #require(account.cloudKitManager)
		#expect(describe(Array(await restarted.loadRequests()), in: outline) == ["document", "row: Alpha edited"], "the requests being sent weren't lost")
		let retaken = try #require(CloudKitActionRequest.beginSending(cloudKitAccountFolder: folder))
		#expect(describe(Array(retaken), in: outline) == ["document", "row: Alpha edited"], "and the next send takes them again")

		// Edited again during that send, which then succeeds: the new edit is still queued.
		try typeIntoRow("Alpha edited", text: "Alpha edited again", in: outline)
		_ = await settledQueue(restarted)
		CloudKitActionRequest.endSending(cloudKitAccountFolder: folder, leftOverRequests: [])
		#expect(describe(Array(await restarted.loadRequests()), in: outline) == ["document", "row: Alpha edited again"])
	}
}
