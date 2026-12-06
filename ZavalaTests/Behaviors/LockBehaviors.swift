//
//  LockBehaviors.swift
//  ZavalaTests
//
//  LC-001 through LC-010.
//  Outlines are locked through `LockFixture`, which stands in for the keychain, except in LC-001, which drives
//  Add Lock itself; a lock session is opened the way the Unlock button does, through
//  `LockSessionManager.unlockOutline`, with the prompt answered by a scripted authenticator.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import AppIntents
import CloudKit
import CoreSpotlight
import Foundation
import LocalAuthentication
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Lock", .serialized)
struct LockBehaviors {

	/// New outlines in the test host's local account, locked, with no lock session open.
	private func lockedOutlines(_ titles: [String], sourceLocation: SourceLocation = #_sourceLocation) async throws -> [Outline] {
		let account = try #require(appDelegate.accountManager.localAccount, sourceLocation: sourceLocation)
		var outlines = [Outline]()
		for title in titles {
			let document = account.createOutline(title: title)
			let outline = try #require(document.outline, sourceLocation: sourceLocation)
			try await LockFixture.lock(outline)
			outlines.append(outline)
		}
		return outlines
	}

	/// Waits for the error the coordinator puts on screen when a lock command fails.
	private func errorAlert(_ harness: MainWindowHarness, sourceLocation: SourceLocation = #_sourceLocation) async throws -> UIAlertController {
		try await harness.waitUntil("an error is on screen", sourceLocation: sourceLocation) {
			harness.split.presentedViewController is UIAlertController
		}
		return try #require(harness.split.presentedViewController as? UIAlertController, sourceLocation: sourceLocation)
	}

	private func dismiss(_ alert: UIAlertController, _ harness: MainWindowHarness, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		alert.dismiss(animated: false)
		try await harness.waitUntil("the error is gone", sourceLocation: sourceLocation) {
			harness.split.presentedViewController == nil
		}
	}

	private func delete(_ outlines: [Outline]) {
		guard let account = appDelegate.accountManager.localAccount else { return }
		for outline in outlines {
			if let document = account.findDocument(outline.id) {
				account.deleteDocument(document)
			}
		}
	}

	@Test("LC-001 Add Lock asks the device owner, then locks the outline: it's shown as locked, and its content is hidden once the lock session closes")
	func lc001() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }

		let harness = try await MainWindowHarness.open(["LC1 A"])
		let outline = try #require(harness.document("LC1 A").outline)
		try await harness.open("LC1 A")
		let editor = try #require(harness.split.editorViewController)
		#expect(harness.split.canPerformAction(.addLock, withSender: nil), "an unlocked outline can be locked")
		#expect(try harness.lockBadge("LC1 A") == nil, "an unlocked outline carries no lock symbol")

		let authenticator = LockFixture.allowAuthentication()
		harness.split.addLock(nil)
		try await harness.waitUntil("the outline is locked") { outline.isLocked == true }

		#expect(authenticator.promptCount == 1, "Add Lock should ask the device owner once")
		#expect(try LockKeyManager.retrieveKey(for: outline.id) != nil, "locking should leave a key for the outline")

		// Shown as locked. Add Lock opens the lock session, so what it just locked is still readable: the row's
		// "hidden until unlocked" is about the next time it's opened, not about the moment it's locked.
		await harness.settle()
		#expect(!harness.split.canPerformAction(.addLock, withSender: nil), "a locked outline can't be locked again")
		#expect(harness.split.canPerformAction(.removeLock, withSender: nil), "its lock can be removed")
		#expect(try harness.lockBadge("LC1 A") === UIImage.lockOpen, "the documents list should mark it locked with its session open")
		#expect(LockSessionManager.shared.isUnlocked(outline.id), "Add Lock leaves the session open")
		#expect(!editor.isShowingLockedView, "the content stays readable while the session is open")

		// Hidden as soon as the session closes.
		harness.split.lockNow(nil)
		await harness.settle()
		#expect(editor.isShowingLockedView, "with the session closed the editor shows the locked screen")
		#expect(editor.collectionView.isHidden, "and hides the rows")
		#expect(try harness.lockBadge("LC1 A") === UIImage.lock, "the documents list should mark the session closed")

		await harness.close()
	}

	@Test("LC-002 Locking takes the outline out of the Spotlight index, and Remove Lock puts it back")
	func lc002() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }

		let index = try #require(DocumentIndexer.searchableIndex as? InMemorySearchableIndex,
								 "the test host should be indexing into memory, not into the real Spotlight index")
		let harness = try await MainWindowHarness.open(["LC2 A"])
		let document = try harness.document("LC2 A")
		let outline = try #require(document.outline)
		let identifier = document.id.description
		try await harness.open("LC2 A")

		// An unlocked outline is in the index: this is what every edit does (`EditorViewController.updateSpotlightIndex`).
		DocumentIndexer.updateIndex(for: document)
		#expect(index.indexedIdentifiers.contains(identifier), "an unlocked outline is indexed")
		#expect(index.items[identifier]?.attributeSet.title == "LC2 A", "and it's indexed under its own title")

		LockFixture.allowAuthentication()
		harness.split.addLock(nil)
		try await harness.waitUntil("the outline is locked") { outline.isLocked == true }
		#expect(!index.indexedIdentifiers.contains(identifier), "locking should take it out of the index")

		harness.split.removeLock(nil)
		try await harness.waitUntil("the lock is gone") { outline.isLocked == false }
		#expect(index.indexedIdentifiers.contains(identifier), "Remove Lock should put it back")
		#expect(index.items[identifier]?.attributeSet.title == "LC2 A", "with its title again")

		await harness.close()
	}

	@Test("LC-003 Opening a locked outline shows a locked screen whose Unlock button asks; once unlocked it stays open until it's locked again")
	func lc003() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }

		let harness = try await MainWindowHarness.open(["LC3 Locked", "LC3 Other"])
		let outline = try #require(harness.document("LC3 Locked").outline)
		outline.load()
		outline.createRowsInsideAtEnd([Row(outline: outline, topicMarkdown: "Secret")], afterRowContainer: outline)
		await outline.forceSave()
		await outline.unload()
		try await LockFixture.lock(outline)

		// The authenticator is in place before the outline is opened, so its count shows who asks: opening doesn't,
		// the locked screen's Unlock button does.
		let authenticator = LockFixture.allowAuthentication()
		try await harness.open("LC3 Locked")
		let editor = try #require(harness.split.editorViewController)
		#expect(editor.isShowingLockedView, "a locked outline opens onto the locked screen")
		#expect(editor.collectionView.isHidden, "its rows are hidden")
		#expect(authenticator.promptCount == 0, "opening it doesn't ask on its own")

		// What the Unlock button does.
		try await LockSessionManager.shared.unlockOutline(outline)
		await harness.settle()
		#expect(authenticator.promptCount == 1, "unlocking asks the device owner")
		#expect(!editor.isShowingLockedView, "unlocking takes the locked screen away")
		#expect(!editor.collectionView.isHidden, "and shows the rows")
		#expect(editor.collectionView.numberOfItems(inSection: Outline.Section.rows.rawValue) == 1, "the outline's row is there to read")

		// It stays open: leaving it and coming back doesn't ask again.
		try await harness.open("LC3 Other")
		try await harness.open("LC3 Locked")
		await harness.settle()
		#expect(authenticator.promptCount == 1, "coming back to an open session doesn't ask again")
		#expect(!editor.isShowingLockedView, "and the outline is still readable")

		// Until it's locked again.
		harness.split.lockNow(nil)
		await harness.settle()
		#expect(!LockSessionManager.shared.isUnlocked(outline.id), "Lock Now closes the session")
		#expect(editor.isShowingLockedView, "and the locked screen comes back")

		await harness.close()
	}

	@Test("LC-004 Lock Now re-locks the selected outlines whose lock session is open, and leaves the others open; it's unavailable when no selected outline has one")
	func lc004() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }

		let harness = try await MainWindowHarness.open(["LC4 A", "LC4 B"])
		let a = try #require(harness.document("LC4 A").outline)
		let b = try #require(harness.document("LC4 B").outline)
		try await LockFixture.lock(a)
		try await LockFixture.lock(b)

		LockFixture.allowAuthentication()
		try await LockSessionManager.shared.unlockOutline(a)
		try await LockSessionManager.shared.unlockOutline(b)
		#expect(LockSessionManager.shared.isUnlocked(a.id))
		#expect(LockSessionManager.shared.isUnlocked(b.id))

		// Selecting an outline in the documents list is what the menu command acts on.
		try await harness.open("LC4 A")
		#expect(harness.split.canPerformAction(.lockNow, withSender: nil), "Lock Now should be offered for the open session")

		harness.split.lockNow(nil)
		await harness.settle()
		#expect(!LockSessionManager.shared.isUnlocked(a.id), "the selected outline should be locked again")
		#expect(LockSessionManager.shared.isUnlocked(b.id), "an outline that wasn't selected should keep its session")
		#expect(!harness.split.canPerformAction(.lockNow, withSender: nil), "nothing selected has an open session any more")

		await harness.close()
	}

	@Test("LC-005 Open lock sessions close once the app has been in the background past the timeout, and survive a shorter spell")
	func lc005() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }

		let outlines = try await lockedOutlines(["LC5 A", "LC5 B"])
		defer { delete(outlines) }

		let manager = LockSessionManager.shared
		let timeout = manager.backgroundTimeoutInterval
		#if targetEnvironment(macCatalyst)
		#expect(timeout == 8 * 60, "the Mac waits 8 minutes")
		#else
		#expect(timeout == 3 * 60, "iPad waits 3 minutes")
		#endif

		LockFixture.allowAuthentication()
		for outline in outlines {
			try await manager.unlockOutline(outline)
		}

		// A spell shorter than the timeout leaves the sessions alone. The clock moves instead of the test waiting
		// out the real minutes; the handlers are called directly because posting the UIApplication notifications
		// would also suspend the account manager.
		let wentAway = Date()
		LockFixture.setClock(wentAway)
		manager.appDidEnterBackground()
		LockFixture.setClock(wentAway + timeout - 1)
		manager.appWillEnterForeground()
		#expect(outlines.allSatisfy { manager.isUnlocked($0.id) }, "a shorter spell should leave the sessions open")

		// At the timeout they all close, whether or not their outlines are selected anywhere (unlike Lock Now).
		LockFixture.setClock(wentAway)
		manager.appDidEnterBackground()
		LockFixture.setClock(wentAway + timeout)
		manager.appWillEnterForeground()
		#expect(outlines.allSatisfy { !manager.isUnlocked($0.id) }, "at the timeout every session should close")
	}

	@Test("LC-006 Add Lock is unavailable while the outline is shared, and Manage Sharing while it's locked; Share itself isn't gated on the lock")
	func lc006() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }

		let harness = try await MainWindowHarness.open(["LC6 Shared", "LC6 Locked"])
		let shared = try #require(harness.document("LC6 Shared").outline)
		try await harness.open("LC6 Shared")

		#expect(harness.split.canPerformAction(.addLock, withSender: nil), "an outline that isn't shared can be locked")
		#expect(!harness.split.canPerformAction(.manageSharing, withSender: nil), "and has no sharing to manage")

		// Sharing an outline is holding a CKShare for it; the record is built here rather than fetched, since
		// `isCollaborating` only asks whether there is one.
		let zoneID = CKRecordZone.ID(zoneName: "LC6", ownerName: CKCurrentUserDefaultName)
		let rootRecord = CKRecord(recordType: "Outline", recordID: CKRecord.ID(recordName: shared.id.description, zoneID: zoneID))
		shared.cloudKitShareRecord = CKShare(rootRecord: rootRecord)
		await harness.settle()
		#expect(shared.isCollaborating, "the outline should now count as shared")
		#expect(!harness.split.canPerformAction(.addLock, withSender: nil), "a shared outline can't be locked")
		#expect(harness.split.canPerformAction(.manageSharing, withSender: nil), "a shared outline's sharing can be managed")

		try await LockFixture.lock(shared)
		await harness.settle()
		#expect(!harness.split.canPerformAction(.manageSharing, withSender: nil), "a locked outline's sharing can't be managed")

		// Share itself is validated on the editor alone, not on the lock: Add Lock opens the lock session, so the
		// outline it just locked is still offered for sharing.
		try await harness.open("LC6 Locked")
		let locked = try #require(harness.document("LC6 Locked").outline)
		LockFixture.allowAuthentication()
		harness.split.addLock(nil)
		try await harness.waitUntil("the outline is locked") { locked.isLocked == true }
		await harness.settle()
		#expect(harness.split.canPerformAction(.share, withSender: nil), "Share is still offered right after Add Lock")

		// It goes only when the locked screen hides the outline.
		harness.split.lockNow(nil)
		await harness.settle()
		#expect(!harness.split.canPerformAction(.share, withSender: nil), "with the locked screen up, Share goes too")

		await harness.close()
	}

	@Test("LC-007 Shortcuts refuse a locked outline and leave it out of the outlines they offer")
	func lc007() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }

		let outlines = try await lockedOutlines(["LC7 Locked"])
		let locked = outlines[0]
		let account = try #require(appDelegate.accountManager.localAccount)
		let openOutline = try #require(account.createOutline(title: "LC7 Open").outline)
		defer { delete(outlines + [openOutline]) }

		// An action that changes an outline refuses the locked one and works on the other.
		func addRow(to outline: Outline) async throws {
			let intent = AddRowsAppIntent()
			intent.entityID = outline.id
			intent.destination = .insideAtEnd
			intent.topics = ["Added by Shortcuts"]
			_ = try await intent.perform()
		}

		do {
			try await addRow(to: locked)
			Issue.record("Add Rows should refuse a locked outline")
		} catch ZavalaAppIntentError.outlineIsLocked {
			// what we want
		}
		try await addRow(to: openOutline)
		openOutline.load()
		#expect(openOutline.rows.compactMap { $0.topic?.string } == ["Added by Shortcuts"], "control: the same action works on an unlocked outline")
		await openOutline.unload()

		// Finding outlines leaves the locked one out, by name and by id.
		let suggested = try await FindOutlinesEntityQuery().suggestedEntities().map { $0.id }
		#expect(!suggested.contains(locked.id), "a locked outline shouldn't be suggested")
		#expect(suggested.contains(openOutline.id), "control: an unlocked outline is suggested")

		let fetched = await FindOutlinesEntityQuery().entities(for: [locked.id, openOutline.id]).map { $0.id }
		#expect(fetched == [openOutline.id], "asking for a locked outline by id should return nothing for it")
	}

	@Test("LC-008 Remove Lock is offered only for a locked outline; a separate editor window also requires its lock session to be open")
	func lc008() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }

		let harness = try await MainWindowHarness.open(["LC8 A"])
		let outline = try #require(harness.document("LC8 A").outline)
		try await harness.open("LC8 A")
		#expect(!harness.split.canPerformAction(.removeLock, withSender: nil), "an unlocked outline has no lock to remove")

		try await LockFixture.lock(outline)
		await harness.settle()
		#expect(harness.split.canPerformAction(.removeLock, withSender: nil), "a locked outline's lock can be removed")
		await harness.close()

		// A separate editor window asks for the lock session as well, which the main window doesn't.
		let scene = try #require(UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first)
		let window = UIWindow(windowScene: scene)
		window.frame = CGRect(x: 0, y: 0, width: 900, height: 700)
		let container = EditorContainerViewController()
		window.rootViewController = container
		window.makeKeyAndVisible()
		container.loadViewIfNeeded()
		container.editorViewController?.open(outline)
		#expect(!container.canPerformAction(.removeLock, withSender: nil), "the editor window should wait for the lock session")

		LockFixture.allowAuthentication()
		try await LockSessionManager.shared.unlockOutline(outline)
		#expect(container.canPerformAction(.removeLock, withSender: nil), "with the session open the editor window offers it")

		container.editorViewController?.open(nil, saveCurrentOutline: false)
		UIResponder.currentFirstResponder?.resignFirstResponder()
		window.isHidden = true
		window.rootViewController = nil
	}

	@Test("LC-009 Authentication cancelled or failed leaves the outline as it was and shows an error")
	func lc009() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }

		let harness = try await MainWindowHarness.open(["LC9 Open", "LC9 Locked"])
		let open = try #require(harness.document("LC9 Open").outline)
		let locked = try #require(harness.document("LC9 Locked").outline)
		try await LockFixture.lock(locked)

		// Add Lock, refused.
		try await harness.open("LC9 Open")
		LockFixture.refuseAuthentication()
		harness.split.addLock(nil)
		let refusal = try await errorAlert(harness)
		#expect(open.isLocked != true, "a refused Add Lock should leave the outline unlocked")
		#expect(try LockKeyManager.retrieveKey(for: open.id) == nil, "and should leave no key behind")
		#expect(!LockSessionManager.shared.isUnlocked(open.id), "and shouldn't open a lock session")
		#expect(refusal.message == LockError.authenticationFailed.localizedDescription, "the error should say what went wrong")
		try await dismiss(refusal, harness)

		// Remove Lock, cancelled. Cancelling is the other half of the sentence, and it's a different error.
		try await harness.open("LC9 Locked")
		LockFixture.cancelAuthentication()
		harness.split.removeLock(nil)
		let cancellation = try await errorAlert(harness)
		#expect(locked.isLocked == true, "a cancelled Remove Lock should leave the outline locked")
		#expect(try LockKeyManager.retrieveKey(for: locked.id) != nil, "and should keep its key")
		#expect(cancellation.message == LAError(.userCancel).localizedDescription, "the error should be the one the device gave")
		try await dismiss(cancellation, harness)

		// Unlocking, refused: the outline stays behind its locked screen.
		let editor = try #require(harness.split.editorViewController)
		#expect(editor.isShowingLockedView, "the locked outline opened onto the locked screen")
		LockFixture.refuseAuthentication()
		await #expect(throws: LockError.self, "a refused unlock should report the failure") {
			try await LockSessionManager.shared.unlockOutline(locked)
		}
		await harness.settle()
		#expect(!LockSessionManager.shared.isUnlocked(locked.id), "and shouldn't open the session")
		#expect(editor.isShowingLockedView, "and should leave the content hidden")

		await harness.close()
	}

	@Test("LC-010 Every open lock session closes when the device locks")
	func lc010() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }

		let outlines = try await lockedOutlines(["LC10 A", "LC10 B"])
		defer { delete(outlines) }

		LockFixture.allowAuthentication()
		for outline in outlines {
			try await LockSessionManager.shared.unlockOutline(outline)
		}
		#expect(outlines.allSatisfy { LockSessionManager.shared.isUnlocked($0.id) })

		NotificationCenter.default.post(name: UIApplication.protectedDataWillBecomeUnavailableNotification, object: nil)
		await Task.yield()

		#expect(outlines.allSatisfy { !LockSessionManager.shared.isUnlocked($0.id) }, "the device locking should close every session")
	}

}
