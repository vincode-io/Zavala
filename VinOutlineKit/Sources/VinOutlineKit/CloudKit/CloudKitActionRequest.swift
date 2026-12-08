//
//  CloudKitActionRequest.swift
//  
//
//  Created by Maurice Parker on 2/15/21.
//

import Foundation
import CloudKit
import OrderedCollections

@MainActor
public struct CloudKitActionRequest: Codable, Hashable, Equatable {

	private static var actionRequestFileName = "cloudKitRequests.plist"
	private static var inFlightRequestFileName = "cloudKitInFlightRequests.plist"
	
	let zoneName: String
	let zoneOwner: String
	let id: EntityID
	
	var zoneID: CKRecordZone.ID {
		return CKRecordZone.ID(zoneName: zoneName, ownerName: zoneOwner)
	}
	
	var recordID: CKRecord.ID {
		return CKRecord.ID(recordName: id.description, zoneID: zoneID)
	}

	enum CodingKeys: String, CodingKey {
		case zoneName = "zoneName"
		case zoneOwner = "zoneOwner"
		case id = "id"
	}

	public init(zoneID: CKRecordZone.ID, id: EntityID) {
		self.zoneName = zoneID.zoneName
		self.zoneOwner = zoneID.ownerName
		self.id = id
	}
	
	static func append(cloudKitAccountFolder: URL, requests: OrderedSet<CloudKitActionRequest>) {
		guard requests.count != 0 else {
			return
		}
		
		let actionRequestFile = cloudKitAccountFolder.appendingPathComponent(Self.actionRequestFileName)

		var queuedRequests: OrderedSet<CloudKitActionRequest>
		
		if let fileData = try? Data(contentsOf: actionRequestFile) {
			let decoder = PropertyListDecoder()
			
			if let decodedRequests = try? decoder.decode(OrderedSet<CloudKitActionRequest>.self, from: fileData) {
				queuedRequests = decodedRequests
			} else if let decodedRequests = try? decoder.decode(Set<CloudKitActionRequest>.self, from: fileData) {
				queuedRequests = OrderedSet(decodedRequests)
			} else {
				queuedRequests = OrderedSet<CloudKitActionRequest>()
			}
		} else {
			queuedRequests = OrderedSet<CloudKitActionRequest>()
		}
		
		queuedRequests.append(contentsOf: requests)
		Self.save(cloudKitAccountFolder: cloudKitAccountFolder, requests: queuedRequests)
	}
	
	static func clear(cloudKitAccountFolder: URL) {
		save(cloudKitAccountFolder: cloudKitAccountFolder, requests: OrderedSet<CloudKitActionRequest>())
		try? FileManager.default.removeItem(at: inFlightRequestFile(cloudKitAccountFolder))
	}

	/// All requests that haven't been confirmed as sent, including any that are currently in flight.
	static func load(cloudKitAccountFolder: URL) -> OrderedSet<CloudKitActionRequest>? {
		let queuedRequests = load(file: actionRequestFile(cloudKitAccountFolder))
		guard let inFlightRequests = load(file: inFlightRequestFile(cloudKitAccountFolder)) else {
			return queuedRequests
		}

		var requests = inFlightRequests
		requests.append(contentsOf: queuedRequests ?? [])
		return requests
	}

	/// Moves the queued requests into the in-flight file and returns them for sending. Requests added
	/// while the send is in progress go into the (now empty) queue, so an edit made during the send
	/// isn't mistaken for the one being sent. If a previous send never finished, e.g. because the app was
	/// terminated, its in-flight requests are sent again.
	static func beginSending(cloudKitAccountFolder: URL) -> OrderedSet<CloudKitActionRequest>? {
		guard let requests = load(cloudKitAccountFolder: cloudKitAccountFolder), !requests.isEmpty else {
			return nil
		}

		// Write the in-flight file before clearing the queue so that the requests are always on disk somewhere
		save(file: inFlightRequestFile(cloudKitAccountFolder), requests: requests)
		save(cloudKitAccountFolder: cloudKitAccountFolder, requests: OrderedSet<CloudKitActionRequest>())

		return requests
	}

	/// Requeues any requests that didn't get sent and discards the in-flight file.
	static func endSending(cloudKitAccountFolder: URL, leftOverRequests: OrderedSet<CloudKitActionRequest>) {
		// Requeue before removing the in-flight file so that the requests are always on disk somewhere
		append(cloudKitAccountFolder: cloudKitAccountFolder, requests: leftOverRequests)
		try? FileManager.default.removeItem(at: inFlightRequestFile(cloudKitAccountFolder))
	}

}

// MARK: Helpers

private extension CloudKitActionRequest {
	
	static func actionRequestFile(_ cloudKitAccountFolder: URL) -> URL {
		return cloudKitAccountFolder.appendingPathComponent(Self.actionRequestFileName)
	}

	static func inFlightRequestFile(_ cloudKitAccountFolder: URL) -> URL {
		return cloudKitAccountFolder.appendingPathComponent(Self.inFlightRequestFileName)
	}

	static func save(cloudKitAccountFolder: URL, requests: OrderedSet<CloudKitActionRequest>) {
		save(file: actionRequestFile(cloudKitAccountFolder), requests: requests)
	}

	static func save(file: URL, requests: OrderedSet<CloudKitActionRequest>) {
		let encoder = PropertyListEncoder()
		encoder.outputFormat = .binary

		if let encodedIDs = try? encoder.encode(requests) {
			try? encodedIDs.write(to: file)
		}
	}

	static func load(file: URL) -> OrderedSet<CloudKitActionRequest>? {
		guard let fileData = try? Data(contentsOf: file) else { return nil }

		let decoder = PropertyListDecoder()
		if let decodedRequests = try? decoder.decode(OrderedSet<CloudKitActionRequest>.self, from: fileData) {
			return decodedRequests
		} else if let decodedRequests = try? decoder.decode(Set<CloudKitActionRequest>.self, from: fileData) {
			return OrderedSet(decodedRequests)
		}

		return nil
	}
	
}
