//
//  SmokeApp+Screens.swift
//  ZavalaUITests
//
//  Helpers for flows that open the app's other screens: the Settings window, a second outline, and dialogs.
//

import Foundation
import Testing
import XCTest

extension SmokeApp {

	/// Opens the Settings window (Cmd-,) and returns it.
	func openSettings(sourceLocation: SourceLocation = #_sourceLocation) throws -> XCUIElement {
		key(",", .command)
		let settings = app.windows.matching(NSPredicate(format: "title == 'Settings'")).firstMatch
		try require(settings.waitForExistence(timeout: 5), "the Settings window opens", sourceLocation: sourceLocation)
		return settings
	}

	/// Scrolls the Settings list until `element` is on screen (it is only in the tree while it is visible).
	func scrollSettings(_ settings: XCUIElement, to element: XCUIElement, sourceLocation: SourceLocation = #_sourceLocation) throws {
		let list = settings.collectionViews.firstMatch
		for _ in 0..<8 where !element.exists {
			list.scroll(byDeltaX: 0, deltaY: -400)
		}
		try require(element.waitForExistence(timeout: 3), "\(element) is on screen in Settings", sourceLocation: sourceLocation)
	}

	/// Adds another outline: New Outline, then its title, as `newOutline` does for the first one.
	func addOutline(title: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
		let untitled = app.cells.matching(NSPredicate(format: "label == '(No Title)'")).firstMatch
		app.buttons["New Outline"].firstMatch.click()
		if !untitled.waitForExistence(timeout: 5) {
			app.buttons["New Outline"].firstMatch.click()
		}
		try require(untitled.waitForExistence(timeout: 5), "the new outline is listed", sourceLocation: sourceLocation)
		app.textViews.firstMatch.click()
		app.typeText("\(title)\n\n")
		try waitForFocus(on: app.textViews.element(boundBy: 1), "the new outline's first row has keyboard focus", sourceLocation: sourceLocation)
	}

	/// The sidebar cell with this label.
	func sidebarCell(_ label: String) -> XCUIElement {
		app.cells.matching(NSPredicate(format: "label == %@", label)).firstMatch
	}

	/// Polls until the condition holds, up to the timeout; returns whether it did.
	func waitUntil(timeout: Duration = .seconds(5), _ condition: () -> Bool) async -> Bool {
		let deadline = ContinuousClock.now + timeout
		while !condition() {
			if ContinuousClock.now > deadline { return false }
			try? await Task.sleep(for: .milliseconds(100))
		}
		return true
	}
}
