//
//  SyncReceiveBehaviors.swift
//  VinOutlineKitTests
//
//  SY-030 …: what changes on this device when another device's edits arrive.
//  Records are built by hand and given to the zone delegate (see VOKTestCase+Sync); nothing talks to iCloud.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import CloudKit
import Foundation
import Testing
import UIKit
@testable import VinOutlineKit

@Suite("Sync: receiving remote edits")
final class SyncReceiveBehaviors: VOKTestCase {

	private let start = """
		- Alpha
		  > A note on Alpha
		- Bravo
		- Charlie
		  - Charlie child
		"""

	@Test("SY-030 A remote edit to a row's text, note, completion, position, or parent changes that row here")
	func sy030() async throws {
		let (outline, _, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }
		let alpha = try outline.row(titled: "Alpha")
		let bravo = try outline.row(titled: "Bravo")
		let charlie = try outline.row(titled: "Charlie")

		// Text and note.
		try await receive([try serverRecord(for: alpha) {
			$0[Row.CloudKitRecord.Fields.topicData] = self.topicData("Alpha edited", in: outline)
			$0[Row.CloudKitRecord.Fields.noteData] = self.topicData("A new note", in: outline)
		}], in: outline)
		expectOutline(outline, """
			- Alpha edited
			  > A new note
			- Bravo
			- Charlie
			  - Charlie child
			""")

		// Completion.
		try await receive([try serverRecord(for: try outline.row(titled: "Bravo")) { $0[Row.CloudKitRecord.Fields.isComplete] = "1" }], in: outline)
		expectOutline(outline, """
			- Alpha edited
			  > A new note
			- [x] Bravo
			- Charlie
			  - Charlie child
			""")

		// Position: Charlie is moved ahead of Alpha.
		let first = try outline.row(titled: "Alpha edited")
		try await receive([try serverRecord(for: try outline.row(titled: "Charlie")) {
			$0[Row.CloudKitRecord.Fields.order] = FractionalIndex.between(nil, first.order)
		}], in: outline)
		expectOutline(outline, """
			- Charlie
			  - Charlie child
			- Alpha edited
			  > A new note
			- [x] Bravo
			""")

		// Parent: Bravo moves under Alpha.
		let newParent = try outline.row(titled: "Alpha edited")
		try await receive([try serverRecord(for: try outline.row(titled: "Bravo")) {
			$0[Row.CloudKitRecord.Fields.parentRowID] = newParent.id
			$0[Row.CloudKitRecord.Fields.order] = FractionalIndex.between(nil, nil)
		}], in: outline)
		expectOutline(outline, """
			- Charlie
			  - Charlie child
			- Alpha edited
			  > A new note
			  - [x] Bravo
			""")
		_ = (bravo, charlie)
	}

	@Test("SY-031 A row added elsewhere appears under the parent it names, at the place its order value gives")
	func sy031() async throws {
		let (outline, _, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }
		let alpha = try outline.row(titled: "Alpha")
		let bravo = try outline.row(titled: "Bravo")
		let charlie = try outline.row(titled: "Charlie")
		let child = try outline.row(titled: "Charlie child")

		try await receive([
			// Between Alpha and Bravo, at the top level.
			newRowRecord(text: "Between", order: FractionalIndex.between(alpha.order, bravo.order), parent: nil, in: outline),
			// Before everything.
			newRowRecord(text: "First", order: FractionalIndex.between(nil, alpha.order), parent: nil, in: outline),
			// After Charlie's only child.
			newRowRecord(text: "Second child", order: FractionalIndex.between(child.order, nil), parent: charlie, in: outline),
		], in: outline)

		expectOutline(outline, """
			- First
			- Alpha
			  > A note on Alpha
			- Between
			- Bravo
			- Charlie
			  - Charlie child
			  - Second child
			""")
	}

	@Test("SY-032 A row deleted elsewhere disappears here, and its children go with it, even if their own deletions haven't arrived")
	func sy032() async throws {
		let (outline, _, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }
		let bravo = try outline.row(titled: "Bravo")
		let charlie = try outline.row(titled: "Charlie")

		try await receive([], deleted: [bravo.cloudKitRecordID], in: outline)
		expectOutline(outline, """
			- Alpha
			  > A note on Alpha
			- Charlie
			  - Charlie child
			""")

		// Only the parent's deletion is delivered: its child is not left behind at the top level.
		try await receive([], deleted: [charlie.cloudKitRecordID], in: outline)
		expectOutline(outline, """
			- Alpha
			  > A note on Alpha
			""")
	}

	@Test("SY-033 A picture added, moved, or deleted elsewhere shows up on the right row")
	func sy033() async throws {
		let (outline, _, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }
		let bravo = try outline.row(titled: "Bravo")
		let charlie = try outline.row(titled: "Charlie")
		let picture = ImageBehaviors.red

		// Rows are found by id: a row with a picture has the picture's placeholder at the start of its title.
		func images(_ row: Row) -> [Data] {
			(outline.findImages(rowID: row.id) ?? []).compactMap { $0.data }
		}

		// Added: the picture arrives as its own record, which names its row.
		let local = try attachImage(picture, toRowTitled: "Bravo", in: outline)
		let sent = try #require(outline.findImages(rowID: bravo.id)?.first?.buildRecord())
		let imageID = EntityID.image(outline.id.accountID, outline.id.documentUUID, charlie.id, UUID().uuidString)
		let arriving = CKRecord(recordType: Image.CloudKitRecord.recordType, recordID: CKRecord.ID(recordName: imageID.description, zoneID: CloudKitOutlineZone.defaultZoneID))
		arriving[Image.CloudKitRecord.Fields.row] = CKRecord.Reference(recordID: CKRecord.ID(recordName: charlie.entityID.description, zoneID: CloudKitOutlineZone.defaultZoneID), action: .deleteSelf)
		arriving[Image.CloudKitRecord.Fields.isInNotes] = false
		arriving[Image.CloudKitRecord.Fields.offset] = 0
		arriving[Image.CloudKitRecord.Fields.asset] = CKAsset(fileURL: try #require((sent[Image.CloudKitRecord.Fields.asset] as? CKAsset)?.fileURL))
		_ = local
		try await receive([arriving], in: outline)
		#expect(images(charlie) == [picture], "the picture arrives on the row it names")
		#expect(images(bravo) == [picture], "and the row that already had one keeps it")
		#expect(images(try outline.row(titled: "Alpha")).isEmpty)

		// Moved: its offset in the row's text changes.
		let before = try #require(outline.findImages(rowID: charlie.id)?.first)
		let moved = try #require(before.buildRecord())
		moved[Image.CloudKitRecord.Fields.offset] = 3
		try await receive([moved], in: outline)
		#expect(outline.findImages(rowID: charlie.id)?.first?.offset == 3, "the picture is moved to the new offset")
		#expect(images(charlie) == [picture])

		// Deleted.
		try await receive([], deleted: [CKRecord.ID(recordName: imageID.description, zoneID: CloudKitOutlineZone.defaultZoneID)], deletedType: Image.CloudKitRecord.recordType, in: outline)
		#expect(images(charlie).isEmpty, "the picture is gone")
		#expect(images(bravo) == [picture], "other pictures stay")
	}

	@Test("SY-034 A remote change to the title, numbering style, link settings, lock, or tags updates the document, and tags nothing else uses are removed")
	func sy034() async throws {
		let (outline, account, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }

		// Tags: the document has "keep" and "drop"; the other device removes "drop".
		let keep = try #require(account.createTag(name: "keep"))
		let drop = try #require(account.createTag(name: "drop"))
		outline.createTag(keep)
		outline.createTag(drop)
		outline.clearSyncData()
		#expect(Set(outline.tags.map(\.name)) == ["keep", "drop"])

		TestLockKeys.shared.install()
		_ = TestLockKeys.shared.createKey(for: outline.id)

		let record = try #require(outline.buildRecord())
		record[Outline.CloudKitRecord.Fields.title] = "Renamed elsewhere"
		record[Outline.CloudKitRecord.Fields.numberingStyle] = Outline.NumberingStyle.legal.rawValue
		record[Outline.CloudKitRecord.Fields.automaticallyCreateLinks] = false
		record[Outline.CloudKitRecord.Fields.automaticallyChangeLinkTitles] = true
		record[Outline.CloudKitRecord.Fields.checkSpellingWhileTyping] = false
		record[Outline.CloudKitRecord.Fields.correctSpellingAutomatically] = false
		record[Outline.CloudKitRecord.Fields.tagNames] = ["keep", "added"]
		record[Outline.CloudKitRecord.Fields.isLocked] = true
		try await deliver([record], to: account)
		try await reopen(outline)

		#expect(outline.title == "Renamed elsewhere")
		#expect(outline.numberingStyle == .legal)
		#expect(outline.automaticallyCreateLinks == false)
		#expect(outline.automaticallyChangeLinkTitles == true)
		#expect(outline.checkSpellingWhileTyping == false)
		#expect(outline.correctSpellingAutomatically == false)
		#expect(outline.isLocked == true)
		#expect(Set(outline.tags.map(\.name)) == ["keep", "added"], "the tags follow the other device's list")
		#expect(account.tags?.map(\.name).contains("drop") != true, "a tag nothing else uses is removed from the account")
		#expect(account.tags?.map(\.name).contains("keep") == true)
	}

	@Test("SY-035 A document created elsewhere appears in the account, and one deleted elsewhere is removed from it")
	func sy035() async throws {
		let (outline, account, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }

		let newID = EntityID.document(account.id.accountID, UUID().uuidString)
		let created = CKRecord(recordType: Outline.CloudKitRecord.recordType,
							   recordID: CKRecord.ID(recordName: newID.description, zoneID: CloudKitOutlineZone.defaultZoneID))
		created[Outline.CloudKitRecord.Fields.title] = "From another device"
		created[Outline.CloudKitRecord.Fields.created] = Date()
		created[Outline.CloudKitRecord.Fields.updated] = Date()

		try await deliver([created], to: account)
		let arrived = try #require(account.findDocument(newID), "the document should be in the account")
		#expect(arrived.outline?.title == "From another device")
		#expect(arrived.isCloudKit)
		#expect(account.documents?.count == 2, "it joins the document that was already there")

		try await deliver([], deleted: [created.recordID], deletedType: Outline.CloudKitRecord.recordType, to: account)
		#expect(account.findDocument(newID) == nil, "the deleted document is gone")
		#expect(account.documents?.count == 1)
		#expect(account.findDocument(outline.id) != nil, "the other document is untouched")
	}

	@Test("SY-038 A document changed by sync posts a notification, and a record that changes nothing doesn't")
	func sy038() async throws {
		let (outline, account, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }
		// Other tests run at the same time, so only this outline's notifications count.
		var posted = [Document]()
		let outlineID = outline.id
		let observer = NotificationCenter.default.addObserver(forName: .DocumentDidChangeBySync, object: nil, queue: nil) { note in
			if let document = note.object as? Document, document.id == outlineID { MainActor.assumeIsolated { posted.append(document) } }
		}
		defer { NotificationCenter.default.removeObserver(observer) }

		let bravo = try outline.row(titled: "Bravo")
		try await deliver([try serverRecord(for: bravo) { $0[Row.CloudKitRecord.Fields.topicData] = self.topicData("Bravo changed", in: outline) }], to: account)
		#expect(posted.count == 1, "a change posts the notification once")

		// A record that matches the row as it is now.
		try await reopen(outline)
		let matching = try serverRecord(for: try outline.row(titled: "Bravo changed")) { _ in }
		let before = posted.count
		try await deliver([matching], to: account)
		#expect(posted.count == before, "a record that matches what the device already has posts nothing")
	}

	@Test("SY-037 A remote change to a row with a pending local update is ignored until that update has been sent; other rows take the change at once")
	func sy037() async throws {
		let (outline, account, manager, accountManager) = try await makeManagedCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }

		// An edit made here and not yet sent.
		try typeIntoRow("Alpha", text: "Alpha local", in: outline)
		#expect(describe(await settledQueue(manager), in: outline).contains("row: Alpha local"), "the edit is waiting to be sent")

		let alpha = try outline.row(titled: "Alpha local")
		let bravo = try outline.row(titled: "Bravo")
		let alphaRemote = try serverRecord(for: alpha) { $0[Row.CloudKitRecord.Fields.topicData] = self.topicData("Alpha remote", in: outline) }
		let bravoRemote = try serverRecord(for: bravo) { $0[Row.CloudKitRecord.Fields.topicData] = self.topicData("Bravo remote", in: outline) }
		try await deliver([alphaRemote, bravoRemote], to: account)
		try await reopen(outline)
		expectOutline(outline, """
			- Alpha local
			  > A note on Alpha
			- Bravo remote
			- Charlie
			  - Charlie child
			""")

		// Once the update has been sent, the queue is empty and the same change is taken.
		await clearQueue(manager, accountManager)
		try await deliver([alphaRemote], to: account)
		try await reopen(outline)
		expectOutline(outline, """
			- Alpha remote
			  > A note on Alpha
			- Bravo remote
			- Charlie
			  - Charlie child
			""")
	}
}
