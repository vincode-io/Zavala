//
//  OpenQuicklyBehaviors.swift
//  ZavalaTests
//
//  OQ-003. The dialog with Done and Cancel is the one `showOpenQuickly` presents off the Mac, so the test builds
//  it from the storyboard rather than going through the menu command, which on Mac Catalyst opens the one-field
//  sheet instead (that sheet has no Done; OQ-001 and OQ-002 cover it at L3).
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Open Quickly", .serialized)
struct OpenQuicklyBehaviors {

	@Test("OQ-003 Done is disabled until the typed text matches at least one result")
	func oq003() async throws {
		let account = try #require(appDelegate.accountManager.localAccount)
		let document = account.createOutline(title: "OQ3 Findable")
		defer { account.deleteDocument(document) }

		let navigation = try #require(UIStoryboard.openQuickly.instantiateViewController(withIdentifier: "OpenQuicklyViewControllerNav") as? UINavigationController)
		let dialog = try #require(navigation.topViewController as? OpenQuicklyViewController)
		dialog.loadViewIfNeeded()

		#expect(!dialog.doneBarButtonItem.isEnabled, "Done starts disabled, with nothing typed")

		try await type("No Such Outline", into: dialog)
		#expect(!dialog.doneBarButtonItem.isEnabled, "text that matches nothing leaves Done disabled")

		try await type("OQ3 Find", into: dialog)
		#expect(dialog.doneBarButtonItem.isEnabled, "text that matches an outline enables Done")

		try await type("", into: dialog)
		#expect(!dialog.doneBarButtonItem.isEnabled, "clearing the text disables it again")
	}

	/// Types into the dialog's field and waits out the field's typing-stopped pause, which is when Done is
	/// updated (`userStoppedTypingHandler`). Setting `text` alone doesn't notify the field, so the action it
	/// listens for is sent the way editing it does. The wait is the field's own `typingStoppedDelay` rather than
	/// a number repeated here, and it doesn't watch Done, so the assertions that follow are free to fail.
	private func type(_ text: String, into dialog: OpenQuicklyViewController) async throws {
		dialog.searchTextField.text = text
		dialog.searchTextField.sendActions(for: .editingChanged)

		let settled = ContinuousClock.now + .seconds(dialog.searchTextField.typingStoppedDelay) + .milliseconds(250)
		while ContinuousClock.now < settled {
			await Task.yield()
			try? await Task.sleep(for: .milliseconds(25))
		}
	}

}
