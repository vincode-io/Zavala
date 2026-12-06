//
//  VOKTestCase+Sync.swift
//  VinOutlineKitTests
//
//  Helpers for the SY behaviors. Sync is tested from the records themselves: an iCloud account that has no
//  `CloudKitManager` (so no `CKContainer`, which needs an entitlement a test host doesn't have), and CKRecords
//  built by hand and handed to the same delegate the app's zone hands its fetched changes to. Nothing here
//  talks to iCloud, and nothing depends on the record shape beyond the field names the app itself defines.
//

import CloudKit
import Foundation
import Testing
import UIKit
import VinCloudKit
@testable import VinOutlineKit

extension VOKTestCase {

	/// An outline in an iCloud account (no manager, so nothing is ever sent), loaded and ready to read.
	@MainActor
	func makeCloudKitOutline(_ dsl: String, sourceLocation: SourceLocation = #_sourceLocation) async throws -> (outline: Outline, account: Account, accountManager: AccountManager) {
		let nodes = try OutlineSnapshot.parse(dsl)
		let accountManager = buildAccountManager()
		try FileManager.default.createDirectory(at: accountManager.cloudKitAccountFolder, withIntermediateDirectories: true)
		let account = Account(accountManager: accountManager, accountType: .cloudKit)
		accountManager.accountsDictionary[AccountType.cloudKit.rawValue] = account

		let document = try await account.importOPML(Data(OutlineSnapshot.opml(nodes).utf8), tags: nil)
		let outline = try #require(document.outline, sourceLocation: sourceLocation)
		#expect(document.isCloudKit, "the document should belong to the iCloud account", sourceLocation: sourceLocation)
		// The account's manager normally supplies the zone.
		outline.zoneID = CloudKitOutlineZone.defaultZoneID
		outline.load()
		OutlineSnapshot.clearEmptyTopics(outline.rows)
		// As if the outline had already been sent: nothing is waiting to be merged.
		outline.visitAllRows { $0.clearSyncData() }
		outline.clearSyncData()
		outline.prepareForViewing()
		if undoManager == nil {
			undoManager = UndoManager()
		}
		return (outline, account, accountManager)
	}

	/// Hands records to the delegate as the zone does after a fetch, then reopens the outline from disk, which is
	/// where the delegate leaves it (it applies the changes, saves, and unloads).
	@MainActor
	func receive(_ records: [CKRecord], deleted: [CKRecord.ID] = [], deletedType: String = "Row", in outline: Outline,
				 sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let account = try #require(outline.account, sourceLocation: sourceLocation)
		try await deliver(records, deleted: deleted, deletedType: deletedType, to: account)
		try await reopen(outline, sourceLocation: sourceLocation)
	}

	/// Hands records to an account's zone delegate, as a fetch does.
	@MainActor
	func deliver(_ records: [CKRecord], deleted: [CKRecord.ID] = [], deletedType: String = "Row", to account: Account) async throws {
		let delegate = CloudKitOutlineZoneDelegate(account: account, zoneID: CloudKitOutlineZone.defaultZoneID)
		try await delegate.cloudKitDidModify(changed: records, deleted: deleted.map { (recordType: deletedType, recordID: $0) })
	}

	/// What the server would hold for a row right now: its record, changed by `edit`.
	@MainActor
	func serverRecord(for row: Row, sourceLocation: SourceLocation = #_sourceLocation, _ edit: (CKRecord) -> Void = { _ in }) throws -> CKRecord {
		let record = try #require(row.buildRecord(), "the row has no record", sourceLocation: sourceLocation)
		edit(record)
		return record
	}

	/// The stored form of a row's text, as it travels in a record.
	@MainActor
	func topicData(_ text: String, in outline: Outline) -> Data? {
		// The same encoding `Row.topic`'s setter uses, without making a row (which, in an account with a manager, would queue a send).
		NSAttributedString(string: text, attributes: [.font: UIFont.preferredFont(forTextStyle: .body)]).toData()
	}

	/// A record for a row that exists only on the server, under `parent` (nil for the top level).
	@MainActor
	func newRowRecord(text: String, order: String, parent: Row?, id: String = UUID().uuidString, in outline: Outline) -> CKRecord {
		let rowID = EntityID.row(outline.id.accountID, outline.id.documentUUID, id)
		let record = CKRecord(recordType: Row.CloudKitRecord.recordType,
							  recordID: CKRecord.ID(recordName: rowID.description, zoneID: CloudKitOutlineZone.defaultZoneID))
		let parentRecordID = CKRecord.ID(recordName: parent?.entityID.description ?? outline.id.description, zoneID: CloudKitOutlineZone.defaultZoneID)
		record.parent = CKRecord.Reference(recordID: parentRecordID, action: .none)
		record[Row.CloudKitRecord.Fields.outline] = CKRecord.Reference(recordID: parentRecordID, action: .deleteSelf)
		record[Row.CloudKitRecord.Fields.subtype] = "text"
		record[Row.CloudKitRecord.Fields.order] = order
		record[Row.CloudKitRecord.Fields.parentRowID] = parent?.id
		record[Row.CloudKitRecord.Fields.isComplete] = "0"
		record[Row.CloudKitRecord.Fields.topicData] = topicData(text, in: outline)
		return record
	}

}

extension VOKTestCase {

	/// What a failed save of `record` tells the device: the copy the server holds instead.
	func conflict(serverRecord record: CKRecord) -> CKError {
		CKError(.serverRecordChanged, userInfo: [CKRecordChangedErrorServerRecordKey: record])
	}

}

extension VOKTestCase {

	/// An outline in an iCloud account that has a `CloudKitManager`, built without a CKContainer (see
	/// `CloudKitManager.containerProvider`): requests queue to disk as in the app, and nothing is ever sent.
	/// The queue starts empty unless `clearQueue` is false.
	@MainActor
	func makeManagedCloudKitOutline(_ dsl: String, clearQueue: Bool = true, sourceLocation: SourceLocation = #_sourceLocation) async throws -> (outline: Outline, account: Account, manager: CloudKitManager, accountManager: AccountManager) {
		CloudKitManager.containerProvider = { nil }
		let nodes = try OutlineSnapshot.parse(dsl)
		let accountManager = buildAccountManager()
		try FileManager.default.createDirectory(at: accountManager.cloudKitAccountFolder, withIntermediateDirectories: true)
		let account = Account(accountManager: accountManager, accountType: .cloudKit)
		accountManager.accountsDictionary[AccountType.cloudKit.rawValue] = account
		account.initializeCloudKit(errorHandler: self)
		let manager = try #require(account.cloudKitManager, sourceLocation: sourceLocation)

		let document = try await account.importOPML(Data(OutlineSnapshot.opml(nodes).utf8), tags: nil)
		let outline = try #require(document.outline, sourceLocation: sourceLocation)
		outline.load()
		OutlineSnapshot.clearEmptyTopics(outline.rows)
		outline.visitAllRows { $0.clearSyncData() }
		outline.clearSyncData()
		outline.prepareForViewing()
		if undoManager == nil {
			undoManager = UndoManager()
		}
		if clearQueue {
			_ = await settledQueue(manager)
			CloudKitActionRequest.clear(cloudKitAccountFolder: accountManager.cloudKitAccountFolder)
		}
		return (outline, account, manager, accountManager)
	}

	/// The requests waiting to be sent, once the manager has finished writing the ones just asked for (it writes
	/// them from a task of its own).
	@MainActor
	func settledQueue(_ manager: CloudKitManager) async -> [CloudKitActionRequest] {
		var last = -1
		for _ in 0..<30 {
			let count = await manager.loadRequests().count
			if count == last { break }
			last = count
			try? await Task.sleep(for: .milliseconds(60))
		}
		return Array(await manager.loadRequests())
	}

	/// Empties the queue, as a successful send does.
	@MainActor
	func clearQueue(_ manager: CloudKitManager, _ accountManager: AccountManager) async {
		_ = await settledQueue(manager)
		CloudKitActionRequest.clear(cloudKitAccountFolder: accountManager.cloudKitAccountFolder)
	}

	/// What each queued request is for, sorted: "document", "row: <text>", "image: <row text>", or "gone" for a
	/// row that no longer exists.
	@MainActor
	func describe(_ requests: [CloudKitActionRequest], in outline: Outline) -> [String] {
		requests.map { request -> String in
			switch request.id {
			case .document:
				return "document"
			case .row(_, _, let rowID):
				return "row: " + (outline.findRow(id: rowID).map { $0.topic?.string ?? "" } ?? "(gone)")
			case .image(_, _, let rowID, _):
				return "image: " + (outline.findRow(id: rowID).map { $0.topic?.string ?? "" } ?? "(gone)")
			default:
				return "other"
			}
		}.sorted()
	}

}

extension Outline {

	@MainActor
	func visitAllRows(_ body: @escaping (Row) -> Void) {
		func visit(_ row: Row) {
			body(row)
			row.rows.forEach { $0.visit(visitor: visit) }
		}
		rows.forEach { $0.visit(visitor: visit) }
	}

}
