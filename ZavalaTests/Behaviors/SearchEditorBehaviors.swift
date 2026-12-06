//
//  SearchEditorBehaviors.swift
//  ZavalaTests
//
//  SR-011, SR-015: what the open editor does around a search. The search itself is L1 (SearchBehaviors).
//  A find session is driven the way the find bar drives it: through `EditorFindSession`, which calls the
//  outline's `search` and the editor's `findInteraction(_:didEnd:)` calls `endSearching`.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Search in the editor", .serialized)
struct SearchEditorBehaviors {

	private static let findCommands: [(name: String, action: Selector)] = [
		("Find", #selector(UIResponder.find(_:))),
		("Find and Replace", #selector(UIResponder.findAndReplace(_:))),
		("Find Next", #selector(UIResponder.findNext(_:))),
		("Find Previous", #selector(UIResponder.findPrevious(_:))),
		("Use Selection for Find", #selector(UIResponder.useSelectionForFind(_:))),
	]

	@Test("SR-011 Find is unavailable while a locked outline shows its locked screen, and offered again once it is unlocked (ZB-025: it is offered, and a search counts the hidden rows' matches)")
	func sr011() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }
		let account = try #require(appDelegate.accountManager.localAccount)
		let secret = try await account.importOPML(Data(OutlineSnapshot.opml(try OutlineSnapshot.parse("""
			- Secret alpha
			- Secret bravo
			- Other
			""")).utf8), tags: nil)
		defer { account.deleteDocument(secret) }
		let lockedOutline = try #require(secret.outline)
		try await LockFixture.lock(lockedOutline)

		let harness = try await MainWindowHarness.open(["SR11 Open"])
		let editor = try #require(harness.split.editorViewController)
		func offered(_ command: (name: String, action: Selector)) -> Bool {
			editor.canPerformAction(command.action, withSender: nil)
		}

		try await harness.open("SR11 Open")
		for command in Self.findCommands {
			#expect(offered(command), "\(command.name) should be offered for an open, unlocked outline")
		}

		// A locked outline opened with no lock session shows the locked screen over its rows.
		editor.open(lockedOutline, saveCurrentOutline: false)
		await harness.settle()
		#expect(editor.isShowingLockedView, "the locked outline should show its locked screen")
		withKnownIssue("ZB-025 Find is offered, and searching finds the hidden rows, while the locked screen is up") {
			for command in Self.findCommands {
				#expect(!offered(command), "\(command.name) shouldn't be offered while the outline is locked")
			}
			// What the find bar would then show: a count of matches in rows the user can't see.
			EditorFindSession(delegate: editor).performSearch(query: "Secret", options: nil)
			#expect(lockedOutline.searchResultCount == 0, "a search shouldn't count matches in a locked outline")
		}
		lockedOutline.endSearching()

		// Unlocking is what the Unlock button does.
		LockFixture.allowAuthentication()
		try await LockSessionManager.shared.unlockOutline(lockedOutline)
		await harness.settle()
		#expect(!editor.isShowingLockedView, "unlocking takes the locked screen away")
		for command in Self.findCommands {
			#expect(offered(command), "\(command.name) should be offered once the outline is unlocked")
		}
		await harness.close()
	}

	/// The ranges of a row's topic that are drawn as search matches, current or not.
	private func highlights(_ editor: EditorHarness, _ title: String) throws -> [NSRange] {
		// While searching, the editor drops the title and tags sections, so the rows are two sections earlier.
		let row = try editor.outline.row(titled: title)
		let index = try #require(row.shadowTableIndex, "\"\(title)\" isn't visible")
		let section = Outline.Section.rows.rawValue - (editor.editor.isSearching ? 2 : 0)
		editor.editor.collectionView.layoutIfNeeded()
		let cell = try #require(editor.editor.collectionView.cellForItem(at: IndexPath(row: index, section: section)) as? EditorRowViewCell,
								"\"\(title)\" has no cell")
		let text = try #require(cell.topicTextView?.textStorage)
		var ranges = [NSRange]()
		let whole = NSRange(location: 0, length: text.length)
		for key in [NSAttributedString.Key.searchResult, .selectedSearchResult] {
			text.enumerateAttribute(key, in: whole) { value, range, _ in
				if value != nil { ranges.append(range) }
			}
		}
		return ranges
	}

	@Test("SR-015 Ending the search removes the match highlights from the rows on screen (ZB-026: they stay)")
	func sr015() async throws {
		let editor = try await EditorHarness.open("""
			- Alpha one
			- Bravo
			- Alpha two
			""")
		try await editor.placeCursor(in: "Bravo", at: 2)

		let session = EditorFindSession(delegate: editor.editor)
		session.performSearch(query: "Alpha", options: nil)
		try await editor.waitUntil("the matches are highlighted in the rows on screen") {
			((try? highlights(editor, "Alpha one")) ?? []).count == 1
		}
		#expect(try highlights(editor, "Alpha one") == [NSRange(location: 0, length: 5)])
		#expect(try highlights(editor, "Alpha two") == [NSRange(location: 0, length: 5)], "every match is highlighted, not only the current one")

		// What the find bar does when it is dismissed.
		editor.outline.endSearching()
		await editor.settle()
		await editor.settle()
		#expect(editor.visibleTitles == ["Alpha one", "Bravo", "Alpha two"], "the whole outline is back")
		let leftOne = try highlights(editor, "Alpha one")
		let leftTwo = try highlights(editor, "Alpha two")
		withKnownIssue("ZB-026 The highlights stay on screen after the search ends, and come back when the rows are reloaded") {
			#expect(leftOne.isEmpty)
			#expect(leftTwo.isEmpty)
		}
		await editor.close()
	}
}
