//
//  LockFixture.swift
//  ZavalaTests
//
//  Locking in the test host. The app asks LocalAuthentication and keeps keys in the iCloud keychain; neither
//  works here (see the seams in LockSessionManager and LockKeyManager), so a test says what the prompt answers
//  and the keys live in memory for the run.
//

import Foundation
import LocalAuthentication
import Testing
import os
@testable import VinOutlineKit
@testable import Zavala

/// Answers lock prompts the way a test asks it to, and counts them.
final class ScriptedAuthenticator: LockAuthenticating, @unchecked Sendable {

	enum Answer: Sendable {
		case allow
		/// The device owner was asked and didn't match: what a wrong fingerprint or passcode gives.
		case refuse
		/// The device owner pressed Cancel, which LocalAuthentication reports as its own error.
		case cancel
	}

	private struct State {
		var answer: Answer
		var promptCount = 0
	}

	private let state: OSAllocatedUnfairLock<State>

	init(_ answer: Answer) {
		state = OSAllocatedUnfairLock(initialState: State(answer: answer))
	}

	/// How many times the app has asked since this authenticator was installed.
	var promptCount: Int { state.withLock { $0.promptCount } }

	func authenticate(reason: String) async throws {
		let answer = state.withLock { state -> Answer in
			state.promptCount += 1
			return state.answer
		}
		switch answer {
		case .allow:
			break
		case .refuse:
			throw LockError.authenticationFailed
		case .cancel:
			throw LAError(.userCancel)
		}
	}

}

@MainActor
enum LockFixture {

	/// Back to how the test host starts: nothing unlocked in this session, every prompt refused, no keys.
	/// Call it before and after each test, the way `SettingsFixture.freshInstall()` is used.
	static func reset() {
		LockSessionManager.shared.lockNow()
		LockSessionManager.authenticator = RefusingAuthenticator()
		LockSessionManager.now = { Date() }
		LockKeyManager.keyStore = InMemoryLockKeyStore()
	}

	/// Makes the device owner say yes to the next prompts, and returns the authenticator so a test can count them.
	@discardableResult
	static func allowAuthentication() -> ScriptedAuthenticator {
		let authenticator = ScriptedAuthenticator(.allow)
		LockSessionManager.authenticator = authenticator
		return authenticator
	}

	/// Makes the device owner refuse the next prompts, the way a wrong fingerprint does.
	@discardableResult
	static func refuseAuthentication() -> ScriptedAuthenticator {
		let authenticator = ScriptedAuthenticator(.refuse)
		LockSessionManager.authenticator = authenticator
		return authenticator
	}

	/// Makes the device owner cancel the next prompts, the way the dialog's Cancel button does.
	@discardableResult
	static func cancelAuthentication() -> ScriptedAuthenticator {
		let authenticator = ScriptedAuthenticator(.cancel)
		LockSessionManager.authenticator = authenticator
		return authenticator
	}

	/// Puts the clock the background timeout is measured against at `date`. `reset()` puts the real one back.
	static func setClock(_ date: Date) {
		LockSessionManager.now = { date }
	}

	/// Locks an outline the way Add Lock does, without going through the menu command: a key, the flag, and a save.
	/// Tests of Add Lock itself (LC-001) drive the command instead.
	static func lock(_ outline: Outline) async throws {
		let key = try LockKeyManager.createKey(for: outline.id)
		outline.load()
		outline.encryptionService = OutlineEncryptionService(key: key)
		outline.update(isLocked: true)
		await outline.forceSave()
		await outline.unload()
	}

}
