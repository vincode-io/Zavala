//
//  Row+CloudKit.swift
//
//
//  Created by Maurice Parker on 3/15/23.
//

import Foundation
import CloudKit
import OrderedCollections
import VinCloudKit

extension Row: VCKModel {

	struct CloudKitRecord {
		static let recordType = "Row"
		struct Fields {
			static let outline = "outline"
			static let subtype = "subtype"
			static let topicData = "topicData"
			static let noteData = "noteData"
			static let isComplete = "isComplete"
			static let rowOrder = "rowOrder" // Deprecated, kept for backward compatibility
			static let order = "order"       // Fractional indexing order
			static let parentRowID = "parentRowID" // Parent row ID (nil = parent is Outline)
		}
	}

	public var cloudKitRecordID: CKRecord.ID {
		guard let zoneID = outline?.zoneID else { fatalError("Missing Outline in Row.") }
		return CKRecord.ID(recordName: entityID.description, zoneID: zoneID)
	}

	public func apply(_ record: CKRecord) -> Bool {
		if let metaData = cloudKitMetaData,
		   let recordChangeTag = CKRecord(metaData)?.recordChangeTag,
		   record.recordChangeTag == recordChangeTag {
			return false
		}

		cloudKitMetaData = record.metadata

		var updated = false

		// Handle fractional indexing order field
		if let serverOrderValue = record[Row.CloudKitRecord.Fields.order] as? String {
			if serverOrderValue != order {
				updated = true
				order = serverOrderValue
			}
		}

		// Read legacy rowOrder for migration from old CloudKit format
		if let legacyRowOrder = record[Row.CloudKitRecord.Fields.rowOrder] as? [String], !legacyRowOrder.isEmpty {
			migrationRowOrder = OrderedSet(legacyRowOrder)
		}

		// Handle parentRowID field
		let serverParentIDValue = record[Row.CloudKitRecord.Fields.parentRowID] as? String
		if serverParentIDValue != parentID {
			updated = true
			parentID = serverParentIDValue
		}

		let serverIsComplete = record[Row.CloudKitRecord.Fields.isComplete] as? String == "1" ? true : false
		if serverIsComplete != isComplete {
			updated = true
			isComplete = serverIsComplete
		}

		var serverTopicData = record[Row.CloudKitRecord.Fields.topicData] as? Data
		var serverNoteData = record[Row.CloudKitRecord.Fields.noteData] as? Data

		if outline?.isLocked == true, let encryptionService = outline?.encryptionService {
			serverTopicData = try? encryptionService.decrypt(serverTopicData)
			serverNoteData = try? encryptionService.decrypt(serverNoteData)
		}

		if serverTopicData != topicData {
			updated = true
			topicData = serverTopicData
		}

		if serverNoteData != noteData {
			updated = true
			noteData = serverNoteData
		}

		clearSyncData()

		return updated
	}

	public func apply(_ error: CKError) {
		guard let record = error.serverRecord else { return }
		cloudKitMetaData = record.metadata

		// Capture server values for fractional indexing fields
		serverOrder = record[Row.CloudKitRecord.Fields.order] as? String
		serverParentID = record[Row.CloudKitRecord.Fields.parentRowID] as? String

		serverIsComplete = record[Row.CloudKitRecord.Fields.isComplete] as? String == "1" ? true : false
		serverTopicData = record[Row.CloudKitRecord.Fields.topicData] as? Data
		serverNoteData = record[Row.CloudKitRecord.Fields.noteData] as? Data

		isCloudKitMerging = true
	}

	public func buildRecord() -> CKRecord? {
		guard let zoneID = outline?.zoneID, let parent else {
			return nil
		}

		let parentRecordName: String = if let parentRow = parent as? Row {
			parentRow.entityID.description
		} else {
			(parent as! Outline).id.description
		}

		let record: CKRecord = {
			if let syncMetaData = cloudKitMetaData, let record = CKRecord(syncMetaData) {
				return record
			} else {
				return CKRecord(recordType: Row.CloudKitRecord.recordType, recordID: cloudKitRecordID)
			}
		}()

		let parentRecordID = CKRecord.ID(recordName: parentRecordName, zoneID: zoneID)
		record.parent = CKRecord.Reference(recordID: parentRecordID, action: .none)

		record[Row.CloudKitRecord.Fields.outline] = CKRecord.Reference(recordID: parentRecordID, action: .deleteSelf)
		record[Row.CloudKitRecord.Fields.subtype] = "text"

		// Write empty rowOrder for backward compatibility with older clients
		record[Row.CloudKitRecord.Fields.rowOrder] = [String]()

		// Write fractional indexing order with three-way merge
		let recordOrder = merge(client: order, ancestor: ancestorOrder, server: serverOrder) ?? ""
		record[Row.CloudKitRecord.Fields.order] = recordOrder

		// Write parentRowID with three-way merge
		let recordParentID = merge(client: parentID, ancestor: ancestorParentID, server: serverParentID)
		record[Row.CloudKitRecord.Fields.parentRowID] = recordParentID

		let recordIsComplete = merge(client: isComplete, ancestor: ancestorIsComplete, server: serverIsComplete) ?? false
		record[Row.CloudKitRecord.Fields.isComplete] = recordIsComplete ? "1" : "0"

		let topicString = topicData?.toAttributedString()
		// An ancestor captured as nil means the row had no text before this device's edit, so merge against empty
		// text. Otherwise a nil ancestor reads as "not changed here" and the server's text replaces this device's.
		let ancestorTopicString = hasAncestorTopicData ? ancestorTopicData?.toAttributedString() ?? NSAttributedString() : nil
		let serverTopicString = serverTopicData?.toAttributedString()

		let recordTopicString = merge(client: topicString, ancestor: ancestorTopicString, server: serverTopicString)
		var recordTopicData = recordTopicString?.toData()

		let noteString = noteData?.toAttributedString()
		let ancestorNoteString = hasAncestorNoteData ? ancestorNoteData?.toAttributedString() ?? NSAttributedString() : nil
		let serverNoteString = serverNoteData?.toAttributedString()

		let recordNoteString = merge(client: noteString, ancestor: ancestorNoteString, server: serverNoteString)
		var recordNoteData = recordNoteString?.toData()

		if outline?.isLocked == true, let encryptionService = outline?.encryptionService {
			recordTopicData = try? encryptionService.encrypt(recordTopicData)
			recordNoteData = try? encryptionService.encrypt(recordNoteData)
		}

		record[Row.CloudKitRecord.Fields.topicData] = recordTopicData
		record[Row.CloudKitRecord.Fields.noteData] = recordNoteData

		return record
	}

	public func clearSyncData() {
		isCloudKitMerging = false

		ancestorOrder = nil
		serverOrder = nil

		ancestorParentID = nil
		serverParentID = nil

		ancestorIsComplete = nil
		serverIsComplete = nil

		hasAncestorTopicData = false
		ancestorTopicData = nil
		serverTopicData = nil

		hasAncestorNoteData = false
		ancestorNoteData = nil
		serverNoteData = nil
	}

}
