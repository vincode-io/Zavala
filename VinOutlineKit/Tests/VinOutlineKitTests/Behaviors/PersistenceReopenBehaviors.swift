//
//  PersistenceReopenBehaviors.swift
//  VinOutlineKitTests
//
//  PS-004 … PS-011: what comes back when an outline, or the whole app, is closed and opened again.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit

@Suite("Persistence: reopening more")
final class PersistenceReopenBehaviors: VOKTestCase {

	private let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.preferredFont(forTextStyle: .body)]

	@Test("PS-004 Code formatting reopens as Code")
	func ps004() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			- Bravo
			""")
		defer { deleteAccountManager(accountManager) }
		// Parsing Markdown marks a code span with a custom attribute, which the saved form does not keep. The editor
		// also gives code the system monospaced font, and that font is how Zavala recognizes Code when it reads the
		// text back. This does what the editor does.
		let typed = NSMutableAttributedString(markdownRepresentation: "run `make test` first, then **ship**", attributes: attributes)
		let bodySize = UIFont.preferredFont(forTextStyle: .body).pointSize
		typed.enumerateAttribute(.codeInline, in: NSRange(location: 0, length: typed.length)) { value, range, _ in
			guard value != nil else { return }
			typed.addAttribute(.font, value: UIFont.monospacedSystemFont(ofSize: bodySize - 2, weight: .regular), range: range)
		}
		let alpha = try outline.row(titled: "Alpha")
		alpha.topic = typed
		let before = outline.rows.map { $0.topic?.markdownRepresentation ?? "" }
		#expect(before.first == "run `make test` first, then **ship**", "Control: the code span was recognized when typed.")
		await outline.forceSave()

		try await reopen(outline)

		#expect(outline.rows.map { $0.topic?.markdownRepresentation ?? "" } == before)
	}

	@Test("PS-005 The outline's title, tags, owner, and numbering style reopen unchanged after the app restarts")
	func ps005() async throws {
		let (outline, firstManager) = try await makeOutline("""
			- Alpha
			""")
		var accountManager = firstManager
		defer { deleteAccountManager(accountManager) }
		let account = try #require(accountManager.localAccount)
		let id = outline.id
		outline.update(title: "My Plans")
		outline.update(ownerName: "Pat Example")
		outline.update(ownerEmail: "pat@example.com")
		outline.numberingStyle = .legal
		outline.createTag(try #require(account.createTag(name: "work")))
		outline.createTag(try #require(account.createTag(name: "ideas")))

		accountManager = await restart(accountManager)
		let reopened = try openOutline(id, in: accountManager)

		#expect(reopened.title == "My Plans")
		#expect(reopened.ownerName == "Pat Example")
		#expect(reopened.ownerEmail == "pat@example.com")
		#expect(reopened.numberingStyle == .legal)
		#expect(Set(reopened.tags.map(\.name)) == ["work", "ideas"])
	}

	@Test("PS-006 After many moves, indents, outdents, and undos, the rows reopen in exactly the order they were showing")
	func ps006() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- A
			- B
			- C
			- D
			- E
			- F
			""")
		defer { deleteAccountManager(accountManager) }

		func rows(_ titles: [String]) throws -> [Row] { try titles.map { try outline.row(titled: $0) } }
		func moveDown(_ t: [String]) throws { MoveRowDownCommand(actionName: "Down", undoManager: undoManager, delegate: self, outline: outline, rows: try rows(t), rowStrings: nil).execute() }
		func moveUp(_ t: [String]) throws { MoveRowUpCommand(actionName: "Up", undoManager: undoManager, delegate: self, outline: outline, rows: try rows(t), rowStrings: nil).execute() }
		func indent(_ t: [String]) throws { MoveRowRightCommand(actionName: "Indent", undoManager: undoManager, delegate: self, outline: outline, rows: try rows(t), rowStrings: nil).execute() }
		func outdent(_ t: [String]) throws { MoveRowLeftCommand(actionName: "Outdent", undoManager: undoManager, delegate: self, outline: outline, rows: try rows(t), rowStrings: nil).execute() }

		let initial = OutlineSnapshot.render(OutlineSnapshot.nodes(from: outline))
		try moveDown(["A"])
		try moveDown(["A"])
		try indent(["C"])
		try indent(["D"])
		try moveUp(["F"])
		try moveUp(["F"])
		try outdent(["D"])
		undoManager.undo()
		try moveDown(["B"])
		try indent(["F"])
		undoManager.undo()
		undoManager.undo()
		try moveUp(["E"])
		try indent(["E"])

		let showing = OutlineSnapshot.render(OutlineSnapshot.nodes(from: outline))
		#expect(showing != initial, "Control: the moves changed the outline.")
		#expect(showing.contains("  - "), "Control: the outline has nesting.")
		await outline.forceSave()
		try await reopen(outline)

		expectOutline(outline, showing)
	}

	@Test("PS-007 Images attached to rows reopen on the same rows")
	func ps007() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			- Bravo
			- Charlie
			""")
		defer { deleteAccountManager(accountManager) }
		let forBravo = Data((0..<48).map { UInt8($0) })
		let forCharlie = Data((0..<48).map { UInt8(200 - $0) })
		_ = try attachImage(forBravo, toRowTitled: "Bravo", in: outline)
		_ = try attachImage(forCharlie, toRowTitled: "Charlie", in: outline)
		await outline.forceSave()

		try await reopen(outline)

		expectOutline(outline, """
			- Alpha
			- \u{FFFC}Bravo
			- \u{FFFC}Charlie
			""")
		#expect(try imageData(in: outline, rowTitled: "\u{FFFC}Bravo") == [forBravo])
		#expect(try imageData(in: outline, rowTitled: "\u{FFFC}Charlie") == [forCharlie])
		#expect(try imageData(in: outline, rowTitled: "Alpha") == [])
	}

	@Test("PS-008 Removing the last image from an outline, then reopening, shows no images; a picture added afterwards is kept")
	func ps008() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			- Bravo
			""")
		defer { deleteAccountManager(accountManager) }
		let picture = Data((0..<48).map { UInt8($0) })
		let imageID = try attachImage(picture, toRowTitled: "Bravo", in: outline)
		await outline.forceSave()
		try await reopen(outline)
		#expect(try imageData(in: outline, rowTitled: "\u{FFFC}Bravo") == [picture], "Control: the picture was saved.")

		try outline.row(titled: "\u{FFFC}Bravo").deleteImage(id: imageID)
		await outline.forceSave()
		try await reopen(outline)

		expectOutline(outline, """
			- Alpha
			- Bravo
			""")
		#expect(try imageData(in: outline, rowTitled: "Bravo") == [])

		// A picture added after the last one was removed is saved like any other.
		let another = Data((0..<48).map { UInt8(100 + $0) })
		_ = try attachImage(another, toRowTitled: "Alpha", in: outline)
		await outline.forceSave()
		try await reopen(outline)
		#expect(try imageData(in: outline, rowTitled: "\u{FFFC}Alpha") == [another])
	}

	@Test("PS-009 Rows deleted before saving stay deleted after reopening; so do outlines deleted from the account")
	func ps009() async throws {
		let (outline, firstManager) = try await makeOutline("""
			- Alpha
			  - Alpha child
			- Bravo
			- Charlie
			""")
		var accountManager = firstManager
		defer { deleteAccountManager(accountManager) }
		let account = try #require(accountManager.localAccount)
		let keptID = outline.id

		let doomedDocument = try await account.importOPML(Data(OutlineSnapshot.opml(try OutlineSnapshot.parse("- Doomed")).utf8), tags: nil)
		let doomedID = doomedDocument.id

		let alpha = try outline.row(titled: "Alpha")
		DeleteRowCommand(actionName: "Delete", undoManager: undoManager, delegate: self, outline: outline, rows: [alpha],
						 currentRow: nil, rowStrings: nil, isInOutlineMode: true).execute()
		await outline.forceSave()
		account.deleteDocument(doomedDocument)

		accountManager = await restart(accountManager)
		let reopened = try openOutline(keptID, in: accountManager)

		expectOutline(reopened, """
			- Bravo
			- Charlie
			""")
		#expect(accountManager.localAccount?.findDocument(doomedID) == nil, "The deleted outline came back.")
	}

	@Test("PS-010 An outline that was created, or imported from OPML or Markdown, and then closed without further edits reopens with its content")
	func ps010() async throws {
		let accountManager = buildAccountManager()
		defer { deleteAccountManager(accountManager) }
		let account = try #require(accountManager.localAccount)
		let defaults = Outline.Defaults(ownerName: nil, ownerEmail: nil, ownerURL: nil, numberingStyle: .none, automaticallyCreateLinks: true,
										automaticallyChangeLinkTitles: false, checkSpellingWhileTyping: true, correctSpellingAutomatically: true)

		let fromOPML = try await account.importOPML(Data(OutlineSnapshot.opml(try OutlineSnapshot.parse("""
			- One
			  > a note
			  - One child
			- Two
			""")).utf8), tags: nil)
		let fromMarkdown = try await account.importMarkdown(Data("# Heading\n\n- First\n- Second\n  - Nested\n".utf8), defaults: defaults, tags: nil)
		let created = account.createOutline(title: "Fresh")

		for (name, document, expectedTitles) in [("OPML", fromOPML, ["One", "Two"]),
												 ("Markdown", fromMarkdown, nil as [String]?),
												 ("created", created, [String]())] as [(String, Document, [String]?)] {
			let outline = try #require(document.outline)
			outline.load()
			outline.prepareForViewing()
			// Closed without a single edit after it was made.
			try await dropFromMemory(outline)
			outline.load()
			outline.prepareForViewing()

			if let expectedTitles {
				#expect(outline.rows.map { $0.topic?.string ?? "" } == expectedTitles, "\(name): wrong top-level rows after reopening.")
			} else {
				#expect(!outline.rows.isEmpty, "\(name): the imported content did not come back.")
			}
			if name == "OPML" {
				expectOutline(outline, """
					- One
					  > a note
					  - One child
					- Two
					""")
			}
			if name == "created" {
				#expect(outline.title == "Fresh")
			}
		}
	}

	@Test("PS-011 The list of outlines and the tags exist again when the app restarts")
	func ps011() async throws {
		var accountManager = buildAccountManager()
		defer { deleteAccountManager(accountManager) }
		let account = try #require(accountManager.localAccount)
		let work = try #require(account.createTag(name: "work"))
		_ = account.createTag(name: "home")
		let one = account.createOutline(title: "One", tags: [work])
		let two = account.createOutline(title: "Two")
		let three = account.createOutline(title: "Three")
		let ids = [one.id, two.id, three.id]

		accountManager = await restart(accountManager)

		let restarted = try #require(accountManager.localAccount)
		let documentIDs = Set((restarted.documents ?? []).map(\.id))
		#expect(documentIDs == Set(ids))
		#expect(Set(restarted.documents?.compactMap { $0.title } ?? []) == ["One", "Two", "Three"])
		#expect(Set(restarted.tags?.map(\.name) ?? []) == ["work", "home"])
		#expect(try openOutline(one.id, in: accountManager).tags.map(\.name) == ["work"])
	}

}
