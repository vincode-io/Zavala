//
//  VOKTestCase+Locking.swift
//  VinOutlineKitTests
//
//  Locking an outline in tests, following what the app does (MainCoordinator.addLock / removeLock), with an
//  in-memory key store in place of the keychain.
//

import CryptoKit
import Foundation
import Testing
import os
@testable import VinOutlineKit

/// Stands in for the keychain. Keys are per outline, so tests running side by side don't see each other's.
final class TestLockKeys: @unchecked Sendable {

	static let shared = TestLockKeys()

	private let keys = OSAllocatedUnfairLock<[EntityID: SymmetricKey]>(initialState: [:])
	private let missing = OSAllocatedUnfairLock<Set<EntityID>>(initialState: [])

	/// Makes `Outline.load()` ask this store for keys, as the app does with the keychain.
	@MainActor
	func install() {
		Outline.encryptionServiceProvider = { [self] outlineID in
			guard !missing.withLock({ $0.contains(outlineID) }), let key = keys.withLock({ $0[outlineID] }) else { return nil }
			return OutlineEncryptionService(key: key)
		}
	}

	func createKey(for id: EntityID) -> SymmetricKey {
		let key = SymmetricKey(size: .bits256)
		keys.withLock { $0[id] = key }
		missing.withLock { _ = $0.remove(id) }
		return key
	}

	func deleteKey(for id: EntityID) {
		keys.withLock { _ = $0.removeValue(forKey: id) }
	}

	/// The key still exists but can't be fetched, as when a device has the outline before its keychain has the key.
	func makeUnavailable(_ id: EntityID) {
		missing.withLock { _ = $0.insert(id) }
	}

	func makeAvailable(_ id: EntityID) {
		missing.withLock { _ = $0.remove(id) }
	}

}

extension VOKTestCase {

	/// Add Lock, as the app does it: create the key, mark the outline locked, and write it out encrypted.
	@MainActor
	func lock(_ outline: Outline) async {
		TestLockKeys.shared.install()
		let key = TestLockKeys.shared.createKey(for: outline.id)
		outline.encryptionService = OutlineEncryptionService(key: key)
		outline.update(isLocked: true)
		await outline.forceSave()
	}

	/// Remove Lock, as the app does it: mark the outline unlocked, delete the key, and write it out unencrypted.
	@MainActor
	func removeLock(_ outline: Outline) async {
		outline.update(isLocked: false)
		outline.encryptionService = nil
		TestLockKeys.shared.deleteKey(for: outline.id)
		await outline.forceSave()
	}

	/// An image to attach to a row. The bytes are not a real picture; persistence stores them as they are.
	@MainActor
	func attachImage(_ data: Data, toRowTitled title: String, in outline: Outline) throws -> EntityID {
		let row = try outline.row(titled: title)
		guard case .row(let accountID, let documentID, let rowID) = row.entityID else {
			Issue.record("Unexpected row id")
			throw CancellationError()
		}
		let imageID = EntityID.image(accountID, documentID, rowID, UUID().uuidString)
		row.saveImage(Image(outline: outline, id: imageID, isInNotes: false, offset: 0, data: data))
		return imageID
	}

	@MainActor
	func imageData(in outline: Outline, rowTitled title: String) throws -> [Data] {
		let row = try outline.row(titled: title)
		return (outline.findImages(rowID: row.id) ?? []).compactMap { $0.data }
	}

}
