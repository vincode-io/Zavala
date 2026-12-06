//
//  LockSessionManager.swift
//  Zavala
//
//  Created by Maurice Parker on 3/8/26.
//

import UIKit
import LocalAuthentication
import CryptoKit
import VinOutlineKit

extension Notification.Name {
	static let LockSessionDidClose = Notification.Name("LockSessionDidClose")
	static let LockSessionDidOpen = Notification.Name("LockSessionDidOpen")
}

@MainActor
final class LockSessionManager {

	static let shared = LockSessionManager()

	private(set) var unlockedOutlineIDs = Set<EntityID>()

	private var backgroundEnteredDate: Date?

	/// How long the app may stay in the background before every open lock session closes. Not private, so that a
	/// test can check both sides of it without repeating the platform's number.
	#if targetEnvironment(macCatalyst)
	let backgroundTimeoutInterval: TimeInterval = 8 * 60
	#else
	let backgroundTimeoutInterval: TimeInterval = 3 * 60
	#endif

	private init() {
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(appDidEnterBackground),
			name: UIApplication.didEnterBackgroundNotification,
			object: nil
		)
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(appWillEnterForeground),
			name: UIApplication.willEnterForegroundNotification,
			object: nil
		)
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(deviceDidLock),
			name: UIApplication.protectedDataWillBecomeUnavailableNotification,
			object: nil
		)
	}

	// MARK: - Session State

	func isUnlocked(_ outlineID: EntityID) -> Bool {
		return unlockedOutlineIDs.contains(outlineID)
	}

	func markUnlocked(_ outlineID: EntityID) {
		unlockedOutlineIDs.insert(outlineID)
		NotificationCenter.default.post(name: .LockSessionDidOpen, object: outlineID)
	}

	func lock(_ outlineIDs: Set<EntityID>) {
		let affectedIDs = unlockedOutlineIDs.intersection(outlineIDs)
		guard !affectedIDs.isEmpty else { return }
		unlockedOutlineIDs.subtract(affectedIDs)
		NotificationCenter.default.post(name: .LockSessionDidClose, object: affectedIDs)
	}

	func lockNow() {
		let affectedIDs = unlockedOutlineIDs
		unlockedOutlineIDs.removeAll()
		NotificationCenter.default.post(name: .LockSessionDidClose, object: affectedIDs)
	}

	// MARK: - Authentication

	/// Who answers a lock prompt. The app asks the device owner, through LocalAuthentication. A test host can't:
	/// `evaluatePolicy` puts a real Touch ID or passcode dialog on screen and waits for a person, so the test host
	/// starts with an authenticator that always refuses and a test installs one that answers the way it needs.
	nonisolated(unsafe) static var authenticator: any LockAuthenticating = TestHost.isActive ? RefusingAuthenticator() : DeviceOwnerAuthenticator()

	/// What the background timeout is measured against. The timeout is minutes long, so a test moves this instead
	/// of waiting it out; the app always reads the real clock.
	static var now: () -> Date = { Date() }

	nonisolated func authenticate(reason: String) async throws {
		try await Self.authenticator.authenticate(reason: reason)
	}

	/// Unlock an outline: authenticate and mark as unlocked.
	/// The encryption service is set eagerly during `Outline.load()` via the `encryptionServiceProvider`,
	/// so it doesn't need to be configured here.
	func unlockOutline(_ outline: Outline) async throws {
		try await authenticate(reason: .unlockOutlineAuthPrompt(title: outline.title ?? .outlineControlLabel))
		markUnlocked(outline.id)
	}

	// MARK: - Notification Handlers

	// Not private: a test drives the background timeout through these directly. Posting the real
	// `UIApplication` notifications would also reach `AppDelegate`, which suspends and resumes the account
	// manager — saving and suspending every account file and open document under the test host.

	@objc func appDidEnterBackground() {
		backgroundEnteredDate = Self.now()
	}

	@objc func appWillEnterForeground() {
		guard let date = backgroundEnteredDate else { return }
		let elapsed = Self.now().timeIntervalSince(date)
		if elapsed >= backgroundTimeoutInterval {
			lockNow()
		}
		backgroundEnteredDate = nil
	}

	@objc private func deviceDidLock() {
		lockNow()
	}

}

/// How the app asks for permission to lock, unlock, or remove a lock.
protocol LockAuthenticating: Sendable {
	func authenticate(reason: String) async throws
}

/// The real thing: the device owner's biometrics or passcode.
struct DeviceOwnerAuthenticator: LockAuthenticating {

	func authenticate(reason: String) async throws {
		let context = LAContext()
		var error: NSError?
		guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
			throw LockError.authenticationFailed
		}
		let success = try await context.evaluatePolicy(
			.deviceOwnerAuthentication,
			localizedReason: reason
		)
		guard success else {
			throw LockError.authenticationFailed
		}
	}

}

/// What the test host uses until a test says otherwise, so no run can stop on a system dialog.
struct RefusingAuthenticator: LockAuthenticating {

	func authenticate(reason: String) async throws {
		throw LockError.authenticationFailed
	}

}
