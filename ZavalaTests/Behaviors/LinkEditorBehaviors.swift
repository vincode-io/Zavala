//
//  LinkEditorBehaviors.swift
//  ZavalaTests
//
//  LK-001, 002, 004, 009 and BL-002: copying links, the Edit Link dialog, links surviving row edits, and the
//  backlinks section of an open outline.
//  Copy Row Link and Copy Document Link use the real system clipboard, as the other clipboard tests do, so these
//  tests start and end with it empty.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Links in the editor", .serialized)
struct LinkEditorBehaviors {

	// MARK: Helpers

	/// The links in a row's topic as "text -> url".
	private func links(_ row: Row) -> [String] {
		guard let text = row.topic else { return [] }
		var found = [String]()
		text.enumerateAttribute(.link, in: NSRange(location: 0, length: text.length)) { value, range, _ in
			if let url = value as? URL {
				found.append("\(text.attributedSubstring(from: range).string) -> \(url.absoluteString)")
			}
		}
		return found
	}

	/// The fields and buttons of the open Edit Link dialog (the Mac one, or the sheet on iPad).
	private struct LinkDialog {
		let textField: UITextField
		let linkField: UITextField
		let submit: () -> Void
	}

	private func linkDialog(_ editor: EditorHarness, sourceLocation: SourceLocation = #_sourceLocation) async throws -> LinkDialog {
		try await editor.waitUntil("the Edit Link dialog is showing", sourceLocation: sourceLocation) {
			editor.editor.presentedViewController != nil
		}
		let presented = try #require(editor.editor.presentedViewController, sourceLocation: sourceLocation)
		if let mac = presented as? MacLinkViewController {
			_ = mac.view
			return LinkDialog(textField: mac.textTextField, linkField: mac.linkTextField, submit: { mac.submit(mac) })
		}
		let navigation = try #require(presented as? UINavigationController, "Unexpected dialog \(presented)", sourceLocation: sourceLocation)
		let sheet = try #require(navigation.topViewController as? LinkViewController, sourceLocation: sourceLocation)
		_ = sheet.view
		return LinkDialog(textField: sheet.textTextField, linkField: sheet.linkTextField, submit: { sheet.submit(sheet) })
	}

	/// Selects `range` in the row, opens Edit Link, and returns its fields.
	private func openEditLink(_ editor: EditorHarness, row title: String, range: NSRange, sourceLocation: SourceLocation = #_sourceLocation) async throws -> LinkDialog {
		try await editor.selectText(in: title, range, sourceLocation: sourceLocation)
		try await editor.edit(.editLink, sourceLocation: sourceLocation)
		return try await linkDialog(editor, sourceLocation: sourceLocation)
	}

	private func finish(_ editor: EditorHarness, _ dialog: LinkDialog) async throws {
		dialog.submit()
		try await editor.waitUntil("the dialog is gone") { editor.editor.presentedViewController == nil }
		await editor.settle()
		try await editor.commitTyping()
	}

	// MARK: Copy links

	@Test("LK-001 Copy Row Link puts the current row's Zavala link on the clipboard; with several rows selected it is the first one")
	func lk001() async throws {
		EditorHarness.clearClipboard()
		let editor = try await EditorHarness.open("""
			- Alpha
			- Bravo
			- Charlie
			""")
		let bravo = try editor.outline.row(titled: "Bravo")
		let charlie = try editor.outline.row(titled: "Charlie")

		try await editor.placeCursor(in: "Bravo", at: 2)
		try await editor.edit(.copyRowLink)
		#expect(UIPasteboard.general.url == bravo.entityID.url)
		#expect(UIPasteboard.general.url?.scheme == "zavala")
		#expect(EntityID(url: try #require(UIPasteboard.general.url)) == bravo.entityID)

		EditorHarness.clearClipboard()
		try await editor.selectRows(["Bravo", "Charlie"])
		editor.editor.copyRowLink(nil)
		#expect(UIPasteboard.general.url == bravo.entityID.url, "Bravo is the first of the selected rows.")
		#expect(UIPasteboard.general.url != charlie.entityID.url)

		EditorHarness.clearClipboard()
		await editor.close()
	}

	@Test("LK-002 Copy Document Link puts the selected document's link on the clipboard, and is only available with one document selected")
	func lk002() async throws {
		EditorHarness.clearClipboard()
		let h = try await MainWindowHarness.open(["LK2 A", "LK2 B"])
		#expect(!h.split.canPerformAction(.copyDocumentLink, withSender: nil), "Nothing is selected yet.")

		try await h.open("LK2 B")
		#expect(h.split.canPerformAction(.copyDocumentLink, withSender: nil))
		h.split.copyDocumentLink(nil)
		#expect(UIPasteboard.general.url == (try h.document("LK2 B")).id.url)
		#expect(UIPasteboard.general.url != (try h.document("LK2 A")).id.url)

		EditorHarness.clearClipboard()
		await h.close()
	}

	// MARK: Edit Link

	@Test("LK-004 Edit Link on selected text, or the link under the cursor, opens a dialog with the link and text; saving sets the link, clearing the link leaves the text")
	func lk004() async throws {
		let editor = try await EditorHarness.open("""
			- Alpha beta gamma
			""")
		let row = try editor.outline.row(titled: "Alpha beta gamma")

		// Selected text: the dialog shows it with no link; saving puts the link on exactly that text.
		let add = try await openEditLink(editor, row: "Alpha beta gamma", range: NSRange(location: 6, length: 4))
		#expect(add.textField.text == "beta")
		#expect(add.linkField.text?.isEmpty ?? true)
		add.linkField.text = "https://example.com/page"
		try await finish(editor, add)
		#expect(links(row) == ["beta -> https://example.com/page"])
		#expect(row.topic?.string == "Alpha beta gamma")

		// The link under the cursor: the dialog shows the link and its text.
		try await editor.placeCursor(in: row.topic?.string ?? "", at: 8)
		try await editor.edit(.editLink)
		let change = try await linkDialog(editor)
		#expect(change.textField.text == "beta")
		#expect(change.linkField.text == "https://example.com/page")
		change.linkField.text = "https://example.org/other"
		try await finish(editor, change)
		#expect(links(row) == ["beta -> https://example.org/other"])

		// Clearing the link leaves the text.
		try await editor.placeCursor(in: row.topic?.string ?? "", at: 8)
		try await editor.edit(.editLink)
		let remove = try await linkDialog(editor)
		remove.linkField.text = ""
		try await finish(editor, remove)
		#expect(links(row) == [])
		#expect(row.topic?.string == "Alpha beta gamma")
		await editor.close()
	}

	// MARK: Links through row edits

	@Test("LK-009 A link in a row survives indent, move, and duplicate; undoing the deletion of the linked text restores the link")
	func lk009() async throws {
		let editor = try await EditorHarness.open("""
			- Zero
			- Alpha beta
			- Charlie
			""")
		let row = try editor.outline.row(titled: "Alpha beta")
		let dialog = try await openEditLink(editor, row: "Alpha beta", range: NSRange(location: 6, length: 4))
		dialog.linkField.text = "https://example.com/"
		try await finish(editor, dialog)
		let expected = ["beta -> https://example.com/"]
		#expect(links(row) == expected)

		try await editor.pressMenu(UIKeyCommand.inputDownArrow, [.control, .command])
		expectOutline(editor.outline, """
			- Zero
			- Charlie
			- Alpha beta
			""")
		#expect(links(row) == expected, "Moved")

		try await editor.press("\t")
		expectOutline(editor.outline, """
			- Zero
			- Charlie
			  - Alpha beta
			""")
		#expect(links(row) == expected, "Indented")

		try await editor.pressMenu("r", [.control, .command])
		let copies = editor.outline.rows.flatMap { $0.rows }.filter { $0.topic?.string == "Alpha beta" }
		#expect(copies.count == 2)
		#expect(copies.map(links) == [expected, expected], "Duplicated")

		// Delete the linked word, then undo: the link is back on it.
		let selection = NSRange(location: 6, length: 4)
		editor.editor.restoreCursorPosition(CursorCoordinates(rowID: row.id, isInNotes: false, selection: selection))
		try await editor.waitUntil("the linked word is selected") { editor.cursor?.rowID == row.id && editor.cursor?.selection == selection }
		await editor.settle()
		try await editor.deleteBackward()
		try await editor.commitTyping()
		#expect(row.topic?.string.trimmingCharacters(in: .whitespaces) == "Alpha")
		#expect(links(row) == [])
		let manager = try #require(editor.editor.undoManager)
		manager.undo()
		await editor.settle()
		#expect(row.topic?.string == "Alpha beta")
		#expect(links(row) == expected, "Undone")
		await editor.close()
	}

	// MARK: Backlinks

	@Test("BL-002 An open outline shows a backlinks section below its rows when it has backlinks and no section when it has none")
	func bl002() async throws {
		let editor = try await EditorHarness.open("""
			- Alpha
			- Bravo
			""")
		let account = try #require(appDelegate.accountManager.localAccount)
		let nodes = try OutlineSnapshot.parse("- Linking row")
		let linker = try #require(try await account.importOPML(Data(OutlineSnapshot.opml(nodes).utf8), tags: nil).outline)
		let collection: EditorCollectionView = editor.editor.collectionView
		let backlinks = Outline.Section.backlinks.rawValue
		#expect(collection.numberOfSections <= backlinks, "No backlinks section yet.")

		linker.load()
		let linkingRow = try #require(linker.rows.first)
		linkingRow.topic = NSAttributedString(string: "Linking row", attributes: [.link: try #require(editor.outline.id.url)])
		linker.updateAllLinkRelationships()
		try await editor.waitUntil("the backlinks section appears") { collection.numberOfSections > backlinks }
		#expect(collection.numberOfItems(inSection: backlinks) == 1)
		collection.layoutIfNeeded()
		let lastRow = max((editor.outline.shadowTable?.count ?? 1) - 1, 0)
		let lastRowFrame = collection.layoutAttributesForItem(at: IndexPath(row: lastRow, section: Outline.Section.rows.rawValue))?.frame
		let backlinkFrame = collection.layoutAttributesForItem(at: IndexPath(row: 0, section: backlinks))?.frame
		#expect((backlinkFrame?.minY ?? 0) > (lastRowFrame?.minY ?? .infinity), "The section is below the rows.")

		linkingRow.topic = NSAttributedString(string: "Linking row")
		linker.updateAllLinkRelationships()
		try await editor.waitUntil("the backlinks section goes away") { collection.numberOfSections <= backlinks }

		account.deleteDocument(try #require(account.findDocument(linker.id)))
		await editor.close()
	}

}
