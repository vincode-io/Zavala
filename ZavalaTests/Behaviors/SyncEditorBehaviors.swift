//
//  SyncEditorBehaviors.swift
//  ZavalaTests
//
//  SY-060: what the open editor does when another device's edits arrive. The sync itself is L1
//  (SyncReceiveBehaviors); this checks that the rows on screen follow.
//  The outline lives in an iCloud-type account of its own (its own AccountManager, so the test host's
//  accounts are untouched) that has no CloudKitManager, and the records are built by hand and handed to the
//  zone delegate, as in the L1 tests. Sentences live in planning/behaviors/BEHAVIORS.md.
//

import CloudKit
import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Sync: the open editor", .serialized)
struct SyncEditorBehaviors {

	@Test("SY-060 A remote edit, new row, or deleted row shows in the open editor at once")
	func sy060() async throws {
		// An iCloud account of its own, in its own account manager.
		let folder = FileManager.default.temporaryDirectory.appendingPathComponent("SY060-\(UUID().uuidString)")
		let accountManager = AccountManager(accountsFolderPath: folder.path, errorHandler: appDelegate)
		try FileManager.default.createDirectory(at: accountManager.cloudKitAccountFolder, withIntermediateDirectories: true)
		let account = Account(accountManager: accountManager, accountType: .cloudKit)
		accountManager.accountsDictionary[AccountType.cloudKit.rawValue] = account
		defer { try? FileManager.default.removeItem(at: folder) }

		let editor = try await EditorHarness.open("""
			- Alpha
			- Bravo
			- Charlie
			""", in: account)
		// The account's manager normally supplies the zone.
		editor.outline.zoneID = CloudKitOutlineZone.defaultZoneID
		let delegate = CloudKitOutlineZoneDelegate(account: account, zoneID: CloudKitOutlineZone.defaultZoneID)

		func topicData(_ text: String) -> Data? {
			NSAttributedString(string: text, attributes: [.font: UIFont.preferredFont(forTextStyle: .body)]).toData()
		}
		func show(_ expected: [String], _ what: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
			try await editor.waitUntil("the editor shows \(expected) after \(what)", timeout: .seconds(3), sourceLocation: sourceLocation) {
				editor.displayedTopics == expected
			}
			#expect(editor.visibleTitles == expected, "the outline holds \(expected) after \(what)", sourceLocation: sourceLocation)
		}
		try await show(["Alpha", "Bravo", "Charlie"], "opening it")

		// Text.
		let bravo = try editor.outline.row(titled: "Bravo")
		let edited = try #require(bravo.buildRecord())
		edited[Row.CloudKitRecord.Fields.topicData] = topicData("Bravo edited elsewhere")
		try await delegate.cloudKitDidModify(changed: [edited], deleted: [])
		try await show(["Alpha", "Bravo edited elsewhere", "Charlie"], "a remote text edit")

		// A new row, between Alpha and Bravo.
		let alpha = try editor.outline.row(titled: "Alpha")
		let rowID = EntityID.row(editor.outline.id.accountID, editor.outline.id.documentUUID, UUID().uuidString)
		let added = CKRecord(recordType: Row.CloudKitRecord.recordType, recordID: CKRecord.ID(recordName: rowID.description, zoneID: CloudKitOutlineZone.defaultZoneID))
		let outlineRecordID = CKRecord.ID(recordName: editor.outline.id.description, zoneID: CloudKitOutlineZone.defaultZoneID)
		added.parent = CKRecord.Reference(recordID: outlineRecordID, action: .none)
		added[Row.CloudKitRecord.Fields.outline] = CKRecord.Reference(recordID: outlineRecordID, action: .deleteSelf)
		added[Row.CloudKitRecord.Fields.subtype] = "text"
		added[Row.CloudKitRecord.Fields.order] = FractionalIndex.between(alpha.order, bravo.order)
		added[Row.CloudKitRecord.Fields.isComplete] = "0"
		added[Row.CloudKitRecord.Fields.topicData] = topicData("Added elsewhere")
		try await delegate.cloudKitDidModify(changed: [added], deleted: [])
		try await show(["Alpha", "Added elsewhere", "Bravo edited elsewhere", "Charlie"], "a remote new row")

		// A deleted row.
		let charlie = try editor.outline.row(titled: "Charlie")
		try await delegate.cloudKitDidModify(changed: [], deleted: [(recordType: Row.CloudKitRecord.recordType, recordID: charlie.cloudKitRecordID)])
		try await show(["Alpha", "Added elsewhere", "Bravo edited elsewhere"], "a remote delete")

		await editor.close()
	}
}
