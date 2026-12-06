//
//  CloudKitManager.swift
//  
//
//  Created by Maurice Parker on 2/6/21.
//

#if canImport(UIKit)
import UIKit
#else
import Foundation
#endif
import OSLog
import Network
import SystemConfiguration
import CloudKit
import AsyncAlgorithms
import OrderedCollections
import Semaphore
import VinCloudKit
import VinUtility

public extension Notification.Name {
	static let CloudKitSyncWillBegin = Notification.Name(rawValue: "CloudKitSyncWillBegin")
	static let CloudKitSyncDidComplete = Notification.Name(rawValue: "CloudKitSyncDidComplete")
}

@MainActor
public class CloudKitManager {

	class CombinedRequest {
		var documentRequest: CloudKitActionRequest?
		var rowRequests = [CloudKitActionRequest]()
		var imageRequests = [CloudKitActionRequest]()
	}

	var logger = Logger(subsystem: Bundle.main.bundleIdentifier!, category: "VinOutlineKit")

	let outlineZone: CloudKitOutlineZone

	var isSyncAvailable: Bool {
		return !isSyncing && isNetworkAvailable
	}
	
	/// Makes the iCloud container. A test host has no iCloud entitlement, and `CKContainer(identifier:)` traps
	/// without one, so tests set this to return nil: the manager is then built without a container, queues
	/// requests as usual, and never starts to send or fetch.
	public static var containerProvider: () -> CKContainer? = {
		let orgID = Bundle.main.object(forInfoDictionaryKey: "OrganizationIdentifier") as! String
		return CKContainer(identifier: "iCloud.\(orgID).Zavala")
	}

	public let container: CKContainer?

	private weak var errorHandler: ErrorHandler?
	private weak var account: Account?

	private var cloudKitAccountFolder: URL
	
	private var workTask: Task<(), Never>?
	private var workChannel = AsyncChannel<Void>()
	private var zones = [CKRecordZone.ID: CloudKitOutlineZone]()
	private let requestsSemaphore = AsyncSemaphore(value: 1)
	private let syncSemaphore = AsyncSemaphore(value: 1)

	private var isSyncing = false

	nonisolated private let pathMonitor = NWPathMonitor()
	nonisolated private let pathMonitorQueue = DispatchQueue(label: "com.vincode.VinOutlineKit.pathMonitor")
	private var isNetworkAvailable = true

	init(account: Account, errorHandler: ErrorHandler, cloudKitAccountFolder: URL) {
		self.account = account
		self.container = Self.containerProvider()

		let delegate = CloudKitOutlineZoneDelegate(account: account, zoneID: CloudKitOutlineZone.defaultZoneID)
		self.outlineZone = CloudKitOutlineZone(container: container, delegate: delegate)

		self.zones[outlineZone.zoneID] = outlineZone
		self.errorHandler = errorHandler
		self.cloudKitAccountFolder = cloudKitAccountFolder
		
		migrateSharedDatabaseChangeToken()
		outlineZone.migrateChangeToken()
		
		// Start network monitoring
		pathMonitor.pathUpdateHandler = { [weak self] path in
			Task { [weak self] in
				await self?.updateNetworkStatus(path.status == .satisfied)
			}
		}
		pathMonitor.start(queue: pathMonitorQueue)

		startWorkTask()
	}

	deinit {
		pathMonitor.cancel()
	}

	private func updateNetworkStatus(_ isAvailable: Bool) {
		isNetworkAvailable = isAvailable
	}

	func firstTimeSetup() async {
		do {
			// This will create the record zone if one doesn't exist
			let _ = try await outlineZone.fetchRecordZone()
			try await outlineZone.subscribeToZoneChanges()
			try await subscribeToSharedDatabaseChanges()
		} catch {
			handleError(error)
		}
	}
	
	func addRequest(_ request: CloudKitActionRequest) {
		var requests = OrderedSet<CloudKitActionRequest>()
		requests.append(request)
		addRequests(requests)
	}
	
	func addRequests(_ requests: OrderedSet<CloudKitActionRequest>) {
		Task {
			await requestsSemaphore.wait()
			CloudKitActionRequest.append(cloudKitAccountFolder: cloudKitAccountFolder, requests: requests)
			requestsSemaphore.signal()

			await workChannel.send(())
		}
	}
	
	func loadRequests() async -> OrderedSet<CloudKitActionRequest> {
		await requestsSemaphore.wait()
		let requests = CloudKitActionRequest.load(cloudKitAccountFolder: cloudKitAccountFolder)
		requestsSemaphore.signal()
		return requests ?? []
	}
	
	func receiveRemoteNotification(userInfo: [AnyHashable : Any]) async {
		restartWorkTask()
		
		do {
			if let dbNote = CKDatabaseNotification(fromRemoteNotificationDictionary: userInfo), dbNote.notificationType == .database {
				try await sendChanges()
				try await fetchAllChanges()
			} else if let zoneNote = CKRecordZoneNotification(fromRemoteNotificationDictionary: userInfo), zoneNote.notificationType == .recordZone {
				guard let zoneId = zoneNote.databaseScope == .private ? outlineZone.zoneID : zoneNote.recordZoneID else {
					return
				}
				try await sendChanges()
				try await fetchChanges(zoneID: zoneId)
			}
		} catch {
			handleError(error)
		}
	}
	
	func sync() async {
		restartWorkTask()
		
		guard isNetworkAvailable else {
			return
		}

		// Set this a little early so that any validations using the sync will begin
		// notification will be correct.
		isSyncing = true
		cloudKitSyncWillBegin()

		do {
			try await sendChanges()
			try await fetchAllChanges()
		} catch {
			handleError(error)
		}
		
		cloudKitSyncDidComplete()
	}
	
	func userDidAcceptCloudKitShareWith(_ shareMetadata: CKShare.Metadata) async {
		guard let container else { return }
		isSyncing = true
		cloudKitSyncWillBegin()
		
		return await withCheckedContinuation { continuation in
			Task.detached { [weak self] in
				guard let self else { return }
				
				let op = CKAcceptSharesOperation(shareMetadatas: [shareMetadata])
				op.qualityOfService = CloudKitOutlineZone.qualityOfService
				
				op.acceptSharesResultBlock = { [weak self] result in
					guard let self else { return }
					
					switch result {
					case .success:
						let zoneID = shareMetadata.share.recordID.zoneID
						Task {
							await self.cloudKitSyncWillBegin()
							do {
								try await self.fetchChanges(zoneID: zoneID)
								await self.cloudKitSyncDidComplete()
								continuation.resume()
							} catch {
								await self.handleError(error)
								await self.cloudKitSyncDidComplete()
								continuation.resume()
							}
						}
					case .failure(let error):
						Task {
							await self.handleError(error)
							continuation.resume()
						}
					}
				}
				
				container.add(op)
			}
		}
	}
	
	func generateCKShare(for document: Document) async throws -> CKShare {
		guard let zoneID = document.zoneID, let zone = findZone(zoneID: zoneID) else {
			throw CloudKitOutlineZoneError.unknown
		}
		
		return try await zone.generateCKShare(for: document)
	}
	
	func accountDidDelete(account: Account) {
		var zoneIDs = Set<CKRecordZone.ID>()

		// If the user deletes all the documents prior to deleting the account, we
		// won't reset the default zone unless we add it manually.
		zoneIDs.insert(outlineZone.zoneID)
		
		for doc in account.documents ?? [Document]() {
			if let zoneID = doc.zoneID {
				zoneIDs.insert(zoneID)
			}
		}
		
		updateSharedDatabaseChangeToken(nil)
	}
	
	// We need this function because at one time we didn't store the CKShare records locally. We
	// probably need to keep it, becaust we sometimes miss the CKShare when accepting a shared
	// outline. This fixes that problem.
	func addSyncRecordIfNeeded(document: Document) {
		guard let outline = document.outline,
			  outline.cloudKitShareRecordName != nil && outline.cloudKitShareRecordData == nil,
			  let zoneID = outline.zoneID,
			  isNetworkAvailable else { return }
		
		guard let zone = findZone(zoneID: zoneID) else { return }

		Task { @MainActor in
			if let shareRecord = try? await zone.fetch(externalID: outline.cloudKitShareRecordName!) as? CKShare {
				outline.cloudKitShareRecord = shareRecord
			}
		}
	}
	
}

// MARK: Helpers

private extension CloudKitManager {
	
	func startWorkTask() {
		guard container != nil else { return }
		workTask = Task { [weak self] in
			guard let self else { return }
			for await _ in self.workChannel.debounce(for: .seconds(5)) {
				guard self.isNetworkAvailable else { return }
				if !Task.isCancelled {
					do {
						try await self.sendChanges()
						try await self.fetchAllChanges()
					} catch {
						self.handleError(error)
					}
				}
			}
		}
	}
	
	func stopWorkTask() {
		workTask?.cancel()
		workTask = nil
	}
	
	func restartWorkTask() {
		stopWorkTask()
		startWorkTask()
	}
	
	func handleError(_ error: Error) {
		if let ckError = error as? CKError {
			// Since this happens so frequently and clears itself up eventually, we won't bother the user
			// with it. Instead we try again in another 5 seconds until it succeeds.
			if ckError.code == .networkFailure || ckError.code == .networkUnavailable {
				Task {
					await workChannel.send(())
				}
			} else {
				errorHandler?.presentError(VCKError.ckError(ckError), title: "iCloud Syncing Error")
			}
		} else {
			errorHandler?.presentError(error, title: "iCloud Syncing Error")
		}
	}
	
	func cloudKitSyncWillBegin() {
		NotificationCenter.default.post(name: .CloudKitSyncWillBegin, object: self, userInfo: nil)
	}

	func cloudKitSyncDidComplete() {
		NotificationCenter.default.post(name: .CloudKitSyncDidComplete, object: self, userInfo: nil)
	}

	func findZone(zoneID: CKRecordZone.ID) -> CloudKitOutlineZone? {
		if let zone = zones[zoneID] {
			return zone
		}

		guard let account, let container else {
			return nil
		}
		
		let delegate = CloudKitOutlineZoneDelegate(account: account, zoneID: zoneID)
		let zone = CloudKitOutlineZone(container: container, database: container.sharedCloudDatabase, zoneID: zoneID, delegate: delegate)
		zones[zoneID] = zone
		return zone
	}
	
	func sendChanges() async throws {
		isSyncing = true
		await syncSemaphore.wait()
		defer {
			syncSemaphore.signal()
			isSyncing = false
		}
		
		await requestsSemaphore.wait()
		guard let requests = CloudKitActionRequest.load(cloudKitAccountFolder: cloudKitAccountFolder), !requests.isEmpty else {
			logger.info("No pending requests to send.")
			requestsSemaphore.signal()
			return
		}

		CloudKitActionRequest.clear(cloudKitAccountFolder: cloudKitAccountFolder)
		requestsSemaphore.signal()

		logger.info("Sending \(requests.count) requests.")
		
		let (loadedDocuments, modifications) = loadDocumentsAndStageModifications(requests: requests)

		defer {
			Task {
				for document in loadedDocuments {
					await document.unload()
				}
			}
		}
		
		// Send the grouped changes

		do {
			let leftOverRequests = try await withThrowingTaskGroup(of: ([EntityID], [EntityID]).self, returning: OrderedSet<CloudKitActionRequest>.self) { taskGroup in
				var leftOverRequests = requests

				for zoneID in modifications.keys {
					guard let cloudKitZone = findZone(zoneID: zoneID) else { continue }
					try await cloudKitZone.upgradeAndValidateZoneVersion()

					let (modelsToSave, recordIDsToDelete) = modifications[zoneID]!

					let strategy = VCKModifyStrategy.onlyIfServerUnchanged

					taskGroup.addTask {
						let (completedSaves, completedDeletes) = try await cloudKitZone.modify(modelsToSave: modelsToSave, recordIDsToDelete: recordIDsToDelete, strategy: strategy)
						await self.updateSyncMetaData(savedRecords: completedSaves)

						let savedEntityIDs = completedSaves.compactMap { EntityID(description: $0.recordID.recordName) }
						let deletedEntityIDs = completedDeletes.compactMap { EntityID(description: $0.recordName) }

						return (savedEntityIDs, deletedEntityIDs)
					}

					do {
						for try await (savedEntityIDs, deletedEntityIDs) in taskGroup {
							leftOverRequests.subtract(savedEntityIDs.map { CloudKitActionRequest(zoneID: zoneID, id: $0) })
							leftOverRequests.subtract(deletedEntityIDs.map { CloudKitActionRequest(zoneID: zoneID, id: $0) })
						}
					} catch {
						if let ckError = error as? CKError {
							switch ckError.code {
							case .zoneNotFound:
								account?.deleteAllDocuments(with: zoneID)
								// We remove everything so that we get any child row requests as well. We probably could be more surgical here.
								leftOverRequests.removeAll()
							case .userDeletedZone:
								account?.deleteAllDocuments(with: zoneID)
								throw VCKError.userDeletedZone
							default:
								throw ckError
							}
						} else {
							throw error
						}
					}
				}

				return leftOverRequests
			}

			for mods in modifications.values {
				for save in mods.0 {
					save.clearSyncData()
				}
			}

			self.logger.info("Saving \(leftOverRequests.count) requests.")

			await requestsSemaphore.wait()
			CloudKitActionRequest.append(cloudKitAccountFolder: cloudKitAccountFolder, requests: leftOverRequests)
			requestsSemaphore.signal()
		} catch {
			await requestsSemaphore.wait()
			CloudKitActionRequest.append(cloudKitAccountFolder: cloudKitAccountFolder, requests: requests)
			requestsSemaphore.signal()

			throw error
		}
	}
	
	func fetchAllChanges() async throws {
		guard let container else { return }
		isSyncing = true
		defer {
			isSyncing = false
		}
			
		try await withCheckedThrowingContinuation { continuation in
			Task.detached { [weak self] in
				guard let self else { return }
				
				var zoneIDs = Set<CKRecordZone.ID>()
				zoneIDs.insert(self.outlineZone.zoneID)

				let op = CKFetchDatabaseChangesOperation(previousServerChangeToken: await self.sharedDatabaseChangeToken)
				op.qualityOfService = CloudKitOutlineZone.qualityOfService
				
				op.recordZoneWithIDWasDeletedBlock = { [weak self] zoneID in
					guard let self else { return }
					Task { @MainActor in
						self.account?.deleteAllDocuments(with: zoneID)
					}
				}
				
				op.recordZoneWithIDChangedBlock = { zoneID in
					zoneIDs.insert(zoneID)
				}
				
				op.fetchDatabaseChangesResultBlock = { [weak self] result in
					guard let self else {
						continuation.resume()
						return
					}
					
					switch result {
					case .success((let token, _)):
						let zoneIDs = zoneIDs
						Task {
							await withTaskGroup(of: Void.self) { taskGroup in
								for zoneID in zoneIDs {
									taskGroup.addTask {
										do {
											try await self.fetchChanges(zoneID: zoneID)
										} catch {
											await self.handleError(error)
										}
									}
								}
							}
							
							await self.updateSharedDatabaseChangeToken(token)
							continuation.resume()
						}
					case .failure(let error):
						continuation.resume(throwing: error)
					}
				}
				
				container.sharedCloudDatabase.add(op)
			}
		}
		
	}
	
	func fetchChanges(zoneID: CKRecordZone.ID) async throws {
		await syncSemaphore.wait()
		defer {
			syncSemaphore.signal()
		}
		
		guard let zone = findZone(zoneID: zoneID) else { return }
		try await zone.upgradeAndValidateZoneVersion()

		do {
			try await zone.fetchChangesInZone(incremental: false)
		} catch {
			if let ckError = error as? CKError {
				switch ckError.code {
				case .zoneNotFound:
					account?.deleteAllDocuments(with: zoneID)
				case .userDeletedZone:
					account?.deleteAllDocuments(with: zoneID)
					throw VCKError.userDeletedZone
				default:
					throw error
				}
			} else {
				throw error
			}
		}
	}
	
	/// Internal, not private, so a test can read what the queue would send without sending it.
	internal func loadDocumentsAndStageModifications(requests: OrderedSet<CloudKitActionRequest>) -> ([Document], [CKRecordZone.ID: ([VCKModel], [CKRecord.ID])]) {
		var loadedDocuments = [Document]()
		var modifications = [CKRecordZone.ID: ([VCKModel], [CKRecord.ID])]()

		func addSave(_ zoneID: CKRecordZone.ID, _ model: VCKModel) {
			if let (saves, deletes) = modifications[zoneID] {
				var mutableSaves = saves
				mutableSaves.append(model)
				modifications[zoneID] = (mutableSaves, deletes)
			} else {
				var saves = [VCKModel]()
				saves.append(model)
				let deletes = [CKRecord.ID]()
				modifications[zoneID] = (saves, deletes)
			}
		}
		
		func addDelete(_ request: CloudKitActionRequest) {
			let zoneID = request.zoneID
			let recordID = request.recordID
			addDelete(zoneID, recordID)
		}
		
		func addDelete(_ zoneID: CKRecordZone.ID, _ recordID: CKRecord.ID) {
			if let (saves, deletes) = modifications[zoneID] {
				var mutableDeletes = deletes
				mutableDeletes.append(recordID)
				modifications[zoneID] = (saves, mutableDeletes)
			} else {
				let saves = [VCKModel]()
				var deletes = [CKRecord.ID]()
				deletes.append(recordID)
				modifications[zoneID] = (saves, deletes)
			}
		}

		let combinedRequests = combine(requests: requests)

		for documentUUID in combinedRequests.keys {
			guard let account, let combinedRequest = combinedRequests[documentUUID] else { continue }
			
			// If we don't have a document, we probably have a delete request to send.
			// We don't have to continue processing since we cascade delete our rows.
			guard let document = account.findDocument(documentUUID: documentUUID) else {
				if let docRequest = combinedRequest.documentRequest {
					addDelete(docRequest)
				}
				continue
			}
			
			document.load()
			loadedDocuments.append(document)

			guard let outline = document.outline, let zoneID = outline.zoneID else { continue }

			// This has to be a save for the document
			if combinedRequest.documentRequest != nil {
				addSave(zoneID, outline)
			}

			// Now process all the rows
			for rowRequest in combinedRequest.rowRequests {
				if let row = outline.findRow(id: rowRequest.id.rowUUID) {
					addSave(zoneID, row)
				} else {
					addDelete(rowRequest)
				}
			}
			
			// Now process all the images
			for imageRequest in combinedRequest.imageRequests {
				// if the row is gone, we don't need to process the images because we cascade our deletes
				if let row = outline.findRow(id: imageRequest.id.rowUUID) {
					if let image = row.findImage(id: imageRequest.id) {
						addSave(zoneID, image)
					} else {
						addDelete(imageRequest)
					}
				}
			}
		}
		
		return (loadedDocuments, modifications)
	}
	
	func combine(requests: OrderedSet<CloudKitActionRequest>) -> [String: CombinedRequest] {
		var combinedRequests = [String: CombinedRequest]()

		for request in requests {
			switch request.id {
			case .document(_, let documentUUID):
				if let combinedRequest = combinedRequests[documentUUID] {
					combinedRequest.documentRequest = request
					combinedRequests[documentUUID] = combinedRequest
				} else {
					let combinedRequest = CombinedRequest()
					combinedRequest.documentRequest = request
					combinedRequests[documentUUID] = combinedRequest
				}
			case .row(_, let documentUUID, _):
				if let combinedRequest = combinedRequests[documentUUID] {
					combinedRequest.rowRequests.append(request)
					combinedRequests[documentUUID] = combinedRequest
				} else {
					let combinedRequest = CombinedRequest()
					combinedRequest.rowRequests.append(request)
					combinedRequests[documentUUID] = combinedRequest
				}
			case .image(_, let documentUUID, _, _):
				if let combinedRequest = combinedRequests[documentUUID] {
					combinedRequest.imageRequests.append(request)
					combinedRequests[documentUUID] = combinedRequest
				} else {
					let combinedRequest = CombinedRequest()
					combinedRequest.imageRequests.append(request)
					combinedRequests[documentUUID] = combinedRequest
				}
			default:
				fatalError()
			}
		}
		
		return combinedRequests
	}
	
	// Don't update the sync metadata if we just performed a merge. When that happens what is in the cloud
	// is out of sync with what we currently have a record of. We will immediately do a sync after this,
	// where we will get a batch of data to sync. If we store the metadata of any merged records, we won't
	// try to apply the received record changes in the various mode apply() methods.
	func updateSyncMetaData(savedRecords: [CKRecord]) {
		for savedRecord in savedRecords {
			guard let entityID = EntityID(description: savedRecord.recordID.recordName),
					let outline = account?.findDocument(entityID)?.outline else { continue }
			
			switch savedRecord.recordType {
			case "Outline":
				if !outline.isCloudKitMerging {
					outline.cloudKitMetaData = savedRecord.metadata
				}
			case "Row":
				if let row = outline.findRowContainer(entityID: entityID) as? Row, !row.isCloudKitMerging {
					row.cloudKitMetaData = savedRecord.metadata
				}
			case "Image":
				if let image = (outline.findRowContainer(entityID: entityID) as? Row)?.findImage(id: entityID), !image.isCloudKitMerging {
					image.cloudKitMetaData = savedRecord.metadata
				}
			default:
				break
			}
		}
	}
	
	func subscribeToSharedDatabaseChanges() async throws {
		guard let container else { return }
		let outlineSubscription = sharedDatabaseSubscription(recordType: Outline.CloudKitRecord.recordType)
		let rowSubscription = sharedDatabaseSubscription(recordType: Row.CloudKitRecord.recordType)
		let imageSubscription = sharedDatabaseSubscription(recordType: Image.CloudKitRecord.recordType)

		return try await withCheckedThrowingContinuation { continuation in
			Task.detached { [weak self] in
				guard let self else { return }
				
				let op = CKModifySubscriptionsOperation(subscriptionsToSave: [outlineSubscription, rowSubscription, imageSubscription], subscriptionIDsToDelete: nil)
				op.qualityOfService = CloudKitOutlineZone.qualityOfService
				
				op.modifySubscriptionsResultBlock = { result in
					switch result {
					case .success:
						continuation.resume()
					case .failure(let error):
						continuation.resume(throwing: error)
					}
				}
				
				container.sharedCloudDatabase.add(op)
			}
		}
	}
	
	func sharedDatabaseSubscription(recordType: String) -> CKDatabaseSubscription {
		let subscription = CKDatabaseSubscription(subscriptionID: "\(recordType)-changes")
		subscription.recordType = recordType

		let notificationInfo = CKSubscription.NotificationInfo()
		notificationInfo.shouldSendContentAvailable = true
		subscription.notificationInfo = notificationInfo
		
		return subscription
	}
	
	func migrateSharedDatabaseChangeToken() {
		if let tokenData = UserDefaults.standard.object(forKey: oldSharedDatabaseChangeTokenKey) as? Data {
			account?.sharedDatabaseChangeToken = tokenData
			UserDefaults.standard.removeObject(forKey: oldSharedDatabaseChangeTokenKey)
		}
	}
	
	var oldSharedDatabaseChangeTokenKey: String {
		return "cloudkit.server.token.sharedDatabase"
	}

	var sharedDatabaseChangeToken: CKServerChangeToken? {
		get {
			guard let tokenData = account?.sharedDatabaseChangeToken else { return nil }
			return try? NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from: tokenData)
		}
	}

	func updateSharedDatabaseChangeToken(_ token: CKServerChangeToken?) {
		guard let token, let tokenData = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: false) else {
			return
		}
		account?.sharedDatabaseChangeToken = tokenData
	}
}
