//
//  SyncMergeBehaviors.swift
//  VinOutlineKitTests
//
//  SY-040 …: what happens when two devices changed the same record. A device finds out when its save is refused
//  and the server's copy comes back with the error: the row or outline takes that copy in (`apply(_ error:)`)
//  and the record it sends again (`buildRecord()`) is the merge. The tests walk that two-step, with a CKError
//  built by hand. Sentences live in planning/behaviors/BEHAVIORS.md.
//

import CloudKit
import Foundation
import Testing
import UIKit
@testable import VinOutlineKit

@Suite("Sync: merging concurrent edits")
final class SyncMergeBehaviors: VOKTestCase {

	private let start = """
		- Alpha beta
		- Bravo
		- Charlie
		"""

	/// The text a record carries for a row.
	private func text(_ record: CKRecord, _ field: String) -> String? {
		(record[field] as? Data)?.toAttributedString()?.string
	}

	@Test("SY-040 When two devices change different fields of the same record, both changes survive")
	func sy040() async throws {
		let (outline, _, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }
		let bravo = try outline.row(titled: "Bravo")

		// What the server holds: the row as it was, but completed on the other device.
		let server = try serverRecord(for: bravo) { $0[Row.CloudKitRecord.Fields.isComplete] = "1" }

		// Meanwhile this device edited the text.
		try typeIntoRow("Bravo", text: "Bravo edited here", in: outline)

		bravo.apply(conflict(serverRecord: server))
		let resent = try #require(bravo.buildRecord())
		#expect(text(resent, Row.CloudKitRecord.Fields.topicData) == "Bravo edited here", "this device's edit is kept")
		#expect(resent[Row.CloudKitRecord.Fields.isComplete] as? String == "1", "the other device's completion is kept")

		// The same for the outline's own fields.
		let serverOutline = try #require(outline.buildRecord())
		serverOutline[Outline.CloudKitRecord.Fields.numberingStyle] = Outline.NumberingStyle.decimal.rawValue
		outline.update(title: "Retitled here")
		outline.apply(conflict(serverRecord: serverOutline))
		let resentOutline = try #require(outline.buildRecord())
		#expect(resentOutline[Outline.CloudKitRecord.Fields.title] as? String == "Retitled here")
		#expect(resentOutline[Outline.CloudKitRecord.Fields.numberingStyle] as? String == Outline.NumberingStyle.decimal.rawValue)
	}

	@Test("SY-041 When both devices changed the same field, this device's value is kept; a field only the server changed takes the server's value")
	func sy041() async throws {
		let (outline, _, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }

		// Both changed the title.
		let original = outline.title
		let serverOutline = try #require(outline.buildRecord())
		serverOutline[Outline.CloudKitRecord.Fields.title] = "Title from the server"
		outline.update(title: "Title from this device")
		outline.apply(conflict(serverRecord: serverOutline))
		#expect(try #require(outline.buildRecord())[Outline.CloudKitRecord.Fields.title] as? String == "Title from this device", "a field changed on both is this device's")

		// Only the server changed the numbering style.
		#expect(original != "Title from the server")
		let second = try #require(outline.buildRecord())
		second[Outline.CloudKitRecord.Fields.numberingStyle] = Outline.NumberingStyle.legal.rawValue
		outline.apply(conflict(serverRecord: second))
		#expect(try #require(outline.buildRecord())[Outline.CloudKitRecord.Fields.numberingStyle] as? String == Outline.NumberingStyle.legal.rawValue,
				"a field this device left alone takes the server's value")

		// This device cleared a row's note while the server changed it: the server's note is kept.
		let bravo = try outline.row(titled: "Bravo")
		bravo.note = NSAttributedString(string: "A note")
		bravo.clearSyncData()
		let serverRow = try serverRecord(for: bravo) { $0[Row.CloudKitRecord.Fields.noteData] = self.topicData("Server's note", in: outline) }
		bravo.note = nil
		bravo.apply(conflict(serverRecord: serverRow))
		#expect(text(try #require(bravo.buildRecord()), Row.CloudKitRecord.Fields.noteData) == "Server's note", "a deletion doesn't override a newer value")
	}

	@Test("SY-042 A row's text and its note are merged character by character, not replaced whole")
	func sy042() async throws {
		let (outline, _, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }
		let alpha = try outline.row(titled: "Alpha beta")
		let bravo = try outline.row(titled: "Bravo")

		// The server added a word at the end; this device added one at the start.
		let server = try serverRecord(for: alpha) { $0[Row.CloudKitRecord.Fields.topicData] = self.topicData("Alpha beta SERVER", in: outline) }
		try typeIntoRow("Alpha beta", text: "X Alpha beta", in: outline)
		alpha.apply(conflict(serverRecord: server))
		#expect(text(try #require(alpha.buildRecord()), Row.CloudKitRecord.Fields.topicData) == "X Alpha beta SERVER", "both devices' insertions survive")

		// The note is merged the same way.
		bravo.note = NSAttributedString(string: "note")
		bravo.clearSyncData()
		let serverNote = try serverRecord(for: bravo) { $0[Row.CloudKitRecord.Fields.noteData] = self.topicData("note SERVER", in: outline) }
		bravo.note = NSAttributedString(string: "X note")
		bravo.apply(conflict(serverRecord: serverNote))
		#expect(text(try #require(bravo.buildRecord()), Row.CloudKitRecord.Fields.noteData) == "X note SERVER")

		// A longer insertion in the middle of the text, with the server editing after it, should merge just as well.
		let charlie = try outline.row(titled: "Charlie")
		let serverCharlie = try serverRecord(for: charlie) { $0[Row.CloudKitRecord.Fields.topicData] = self.topicData("Charlie SERVER", in: outline) }
		try typeIntoRow("Charlie", text: "Charlie and LOCAL friends", in: outline)
		charlie.apply(conflict(serverRecord: serverCharlie))
		let merged = text(try #require(charlie.buildRecord()), Row.CloudKitRecord.Fields.topicData)
		#expect(merged == "Charlie and LOCAL friends SERVER")
	}

	@Test("SY-043 Rows inserted at the same place on two devices both appear between their neighbours, and both devices end up with the same order (ZB-029: they don't always)")
	func sy043() async throws {
		let rowX = "11111111-1111-1111-1111-111111111111"
		let rowY = "22222222-2222-2222-2222-222222222222"

		/// The outline after the two rows arrive, one after the other, in the order given.
		func rendered(first: String, second: String) async throws -> String {
			let (outline, _, accountManager) = try await makeCloudKitOutline("""
				- Alpha
				- Bravo
				""")
			defer { deleteAccountManager(accountManager) }
			let alpha = try outline.row(titled: "Alpha")
			let bravo = try outline.row(titled: "Bravo")
			// Both devices ask for the place between Alpha and Bravo, so both choose the same order value.
			let order = FractionalIndex.between(alpha.order, bravo.order)
			func record(_ id: String) -> CKRecord {
				newRowRecord(text: id == rowX ? "From device X" : "From device Y", order: order, parent: nil, id: id, in: outline)
			}
			try await receive([record(first)], in: outline)
			try await receive([record(second)], in: outline)
			return OutlineSnapshot.render(OutlineSnapshot.nodes(from: outline))
		}

		// Rows that tie are put in the order they come out of the outline's row dictionary, which differs from one
		// outline to the next, so one pair of outlines can agree by luck: try several.
		var disagreements = [String]()
		for _ in 0..<4 {
			let xFirst = try await rendered(first: rowX, second: rowY)
			let yFirst = try await rendered(first: rowY, second: rowX)
			for result in [xFirst, yFirst] {
				#expect(result.hasPrefix("- Alpha\n") && result.hasSuffix("- Bravo"), "both rows sit between Alpha and Bravo:\n\(result)")
				#expect(result.contains("From device X") && result.contains("From device Y"), "both rows appear:\n\(result)")
			}
			if xFirst != yFirst { disagreements.append("\(xFirst.replacingOccurrences(of: "\n", with: " "))  versus  \(yFirst.replacingOccurrences(of: "\n", with: " "))") }
		}
		withKnownIssue("ZB-029 Rows with the same order value are ordered by dictionary order, so two devices can disagree", isIntermittent: true) {
			#expect(disagreements.isEmpty, "the two devices ended up with different orders: \(disagreements.first ?? "")")
		}
	}

	@Test("SY-044 A document from the older row-order-list format is given fractional order values the first time it arrives, keeping its order and nesting, and is sent back")
	func sy044() async throws {
		let (existing, account, manager, accountManager) = try await makeManagedCloudKitOutline("- Existing")
		defer { deleteAccountManager(accountManager) }

		let documentID = EntityID.document(account.id.accountID, UUID().uuidString)
		let zone = CloudKitOutlineZone.defaultZoneID
		func rowID(_ uuid: String) -> EntityID { .row(documentID.accountID, documentID.documentUUID, uuid) }

		// The old format: no order values; the document lists its top-level rows, and each row its children.
		let outlineRecord = CKRecord(recordType: Outline.CloudKitRecord.recordType, recordID: CKRecord.ID(recordName: documentID.description, zoneID: zone))
		outlineRecord[Outline.CloudKitRecord.Fields.title] = "Old format"
		outlineRecord[Outline.CloudKitRecord.Fields.created] = Date()
		outlineRecord[Outline.CloudKitRecord.Fields.updated] = Date()
		outlineRecord[Outline.CloudKitRecord.Fields.rowOrder] = ["bravo", "alpha"]

		func legacyRow(_ uuid: String, _ text: String, children: [String] = []) -> CKRecord {
			let record = CKRecord(recordType: Row.CloudKitRecord.recordType, recordID: CKRecord.ID(recordName: rowID(uuid).description, zoneID: zone))
			record[Row.CloudKitRecord.Fields.subtype] = "text"
			record[Row.CloudKitRecord.Fields.isComplete] = "0"
			record[Row.CloudKitRecord.Fields.topicData] = topicData(text, in: existing)
			record[Row.CloudKitRecord.Fields.rowOrder] = children
			return record
		}

		await clearQueue(manager, accountManager)
		try await deliver([outlineRecord,
						   legacyRow("alpha", "Alpha", children: ["alpha-two", "alpha-one"]),
						   legacyRow("bravo", "Bravo"),
						   legacyRow("alpha-one", "Alpha one"),
						   legacyRow("alpha-two", "Alpha two")], to: account)

		let arrived = try #require(account.findDocument(documentID)?.outline, "the document should be in the account")
		arrived.load()
		arrived.prepareForViewing()
		expectOutline(arrived, """
			- Bravo
			- Alpha
			  - Alpha two
			  - Alpha one
			""")
		#expect(arrived.rows.allSatisfy { !$0.order.isEmpty } && arrived.rows.flatMap(\.rows).allSatisfy { !$0.order.isEmpty }, "every row now has an order value")
		let alpha = try arrived.row(titled: "Alpha")
		#expect(alpha.rows.allSatisfy { $0.parentID == alpha.id }, "and its children name it as their parent")
		let sent = describe(await settledQueue(manager), in: arrived)
		#expect(sent == ["row: Alpha", "row: Alpha one", "row: Alpha two", "row: Bravo"], "every migrated row is queued to be sent with its new order: \(sent)")
	}

	@Test("SY-045 The lock state merges like other fields; if the encryption key isn't on this device yet, the rows wait for it and are read once it arrives")
	func sy045() async throws {
		let (outline, _, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }
		let alpha = try outline.row(titled: "Alpha beta")

		// A lock added here while the server still has the outline unlocked: this device's lock is kept.
		// (The lock is set on the outline directly: `update(isLocked:)` queues a send, which needs a CloudKitManager.)
		outline.isLocked = false   // as synced from the server, which says unlocked
		outline.clearSyncData()
		let server = try #require(outline.buildRecord())
		server[Outline.CloudKitRecord.Fields.isLocked] = false
		TestLockKeys.shared.install()
		let lockKey = TestLockKeys.shared.createKey(for: outline.id)
		outline.encryptionService = OutlineEncryptionService(key: lockKey)
		outline.isLocked = true
		await outline.forceSave()
		outline.apply(conflict(serverRecord: server))
		let resent = try #require(outline.buildRecord())
		#expect(resent[Outline.CloudKitRecord.Fields.isLocked] as? Bool == true, "the lock added here is sent again")

		// The outline is locked, and this device doesn't have the key yet when the other device's rows arrive.
		let key = try #require(Outline.encryptionServiceProvider?(outline.id))
		let encryptedRow = try serverRecord(for: alpha) {
			$0[Row.CloudKitRecord.Fields.topicData] = try? key.encrypt(self.topicData("Alpha beta, from the other device", in: outline))
		}
		let outlineRecord = try #require(outline.buildRecord())
		outline.encryptionService = nil
		TestLockKeys.shared.makeUnavailable(outline.id)
		let account = try #require(outline.account)
		let keyArrives = Task { @MainActor in
			try? await Task.sleep(for: .milliseconds(500))
			TestLockKeys.shared.makeAvailable(outline.id)
		}
		let started = Date()
		try await deliver([outlineRecord, encryptedRow], to: account)
		await keyArrives.value
		#expect(Date().timeIntervalSince(started) >= 1.5, "the device waited (2 seconds between tries) for the key")
		try await reopen(outline)
		#expect(try outline.row(titled: "Alpha beta, from the other device").id == alpha.id, "once the key came, the other device's text was read")
	}

	@Test("SY-046 Text typed into a row that had none is merged with the server's text, not replaced by it, even when typed over several saves")
	func sy046() async throws {
		let (outline, _, accountManager) = try await makeCloudKitOutline(start)
		defer { deleteAccountManager(accountManager) }

		// A row with no text, as last synced.
		let bravo = try outline.row(titled: "Bravo")
		bravo.topic = nil
		bravo.clearSyncData()

		// Another device typed into it; this device typed too, saved after a pause and again at the end.
		let server = try serverRecord(for: bravo) { $0[Row.CloudKitRecord.Fields.topicData] = self.topicData("Server", in: outline) }
		bravo.topic = NSAttributedString(string: "Hel")
		bravo.topic = NSAttributedString(string: "Hello")

		// Saved and reloaded before the send, as when the app is quit.
		let reloaded = Row(coder: bravo.toCoder())
		#expect(reloaded.hasAncestorTopicData, "that this device changed the text is kept with the row")
		#expect(reloaded.ancestorTopicData == nil, "and so is the text it changed from: none")

		bravo.apply(conflict(serverRecord: server))
		#expect(text(try #require(bravo.buildRecord()), Row.CloudKitRecord.Fields.topicData) == "HelloServer", "both devices' text is kept")
	}
}
