//
//  LockKeyManager.swift
//  Zavala
//
//  Created by Maurice Parker on 3/8/26.
//

import Foundation
import Security
import CryptoKit
import os
import VinOutlineKit

enum LockError: LocalizedError {
	case keychainWriteFailed(OSStatus)
	case keychainReadFailed(OSStatus)
	case keychainDeleteFailed(OSStatus)
	case authenticationFailed
	case noKeyFound

	var errorDescription: String? {
		switch self {
		case .keychainWriteFailed(let status):
			return String.keychainWriteFailedError(status: status)
		case .keychainReadFailed(let status):
			return String.keychainReadFailedError(status: status)
		case .keychainDeleteFailed(let status):
			return String.keychainDeleteFailedError(status: status)
		case .authenticationFailed:
			return .authenticationFailedError
		case .noKeyFound:
			return .noKeyFoundError
		}
	}
}

/// Where an outline's AES key is kept.
protocol LockKeyStoring: Sendable {
	func createKey(for outlineID: EntityID) throws -> SymmetricKey
	func retrieveKey(for outlineID: EntityID) throws -> SymmetricKey?
	func deleteKey(for outlineID: EntityID) throws
}

final class LockKeyManager {

	/// The app keeps outline keys in the iCloud keychain. A test host can't: the keychain isn't reachable from an
	/// unsigned build (`errSecMissingEntitlement` on the simulator), and from a signed one a test would write real
	/// synchronizable items into the developer's own iCloud keychain. It keeps them in memory instead.
	nonisolated(unsafe) static var keyStore: any LockKeyStoring = TestHost.isActive ? InMemoryLockKeyStore() : KeychainLockKeyStore()

	static func createKey(for outlineID: EntityID) throws -> SymmetricKey {
		try keyStore.createKey(for: outlineID)
	}

	static func retrieveKey(for outlineID: EntityID) throws -> SymmetricKey? {
		try keyStore.retrieveKey(for: outlineID)
	}

	static func deleteKey(for outlineID: EntityID) throws {
		try keyStore.deleteKey(for: outlineID)
	}

}

/// The real store: one synchronizable keychain item per outline.
struct KeychainLockKeyStore: LockKeyStoring {

	private let keychainService = "io.vincode.Zavala.OutlineLock"

	/// Generate a new AES-256 key for an outline and store it in iCloud Keychain.
	func createKey(for outlineID: EntityID) throws -> SymmetricKey {
		let key = SymmetricKey(size: .bits256)
		let keyData = key.withUnsafeBytes { Data($0) }

		let query: [String: Any] = [
			kSecClass as String: kSecClassGenericPassword,
			kSecAttrService as String: keychainService,
			kSecAttrAccount as String: outlineID.description,
			kSecValueData as String: keyData,
			kSecAttrSynchronizable as String: true,
			kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
		]

		let status = SecItemAdd(query as CFDictionary, nil)
		guard status == errSecSuccess else {
			throw LockError.keychainWriteFailed(status)
		}

		return key
	}

	/// Retrieve the AES key for an outline from Keychain.
	func retrieveKey(for outlineID: EntityID) throws -> SymmetricKey? {
		let query: [String: Any] = [
			kSecClass as String: kSecClassGenericPassword,
			kSecAttrService as String: keychainService,
			kSecAttrAccount as String: outlineID.description,
			kSecAttrSynchronizable as String: true,
			kSecReturnData as String: true,
			kSecMatchLimit as String: kSecMatchLimitOne
		]

		var result: AnyObject?
		let status = SecItemCopyMatching(query as CFDictionary, &result)

		guard status == errSecSuccess, let keyData = result as? Data else {
			if status == errSecItemNotFound { return nil }
			throw LockError.keychainReadFailed(status)
		}

		return SymmetricKey(data: keyData)
	}

	/// Delete the key when removing lock from an outline.
	func deleteKey(for outlineID: EntityID) throws {
		let query: [String: Any] = [
			kSecClass as String: kSecClassGenericPassword,
			kSecAttrService as String: keychainService,
			kSecAttrAccount as String: outlineID.description,
			kSecAttrSynchronizable as String: true
		]

		let status = SecItemDelete(query as CFDictionary)
		guard status == errSecSuccess || status == errSecItemNotFound else {
			throw LockError.keychainDeleteFailed(status)
		}
	}

}

/// What the test host uses: keys for the run only, never written anywhere.
final class InMemoryLockKeyStore: LockKeyStoring {

	private let keys = OSAllocatedUnfairLock<[EntityID: SymmetricKey]>(initialState: [:])

	func createKey(for outlineID: EntityID) throws -> SymmetricKey {
		let key = SymmetricKey(size: .bits256)
		keys.withLock { $0[outlineID] = key }
		return key
	}

	func retrieveKey(for outlineID: EntityID) throws -> SymmetricKey? {
		keys.withLock { $0[outlineID] }
	}

	func deleteKey(for outlineID: EntityID) throws {
		keys.withLock { _ = $0.removeValue(forKey: outlineID) }
	}

}
