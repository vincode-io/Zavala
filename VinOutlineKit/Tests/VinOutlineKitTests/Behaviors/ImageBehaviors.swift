//
//  ImageBehaviors.swift
//  VinOutlineKitTests
//
//  IM-005, IM-007, IM-008: how a row's pictures follow the row (duplicate, paste), come in with an import, and stay
//  with the topic or the note they were in. (Pictures in the editor are IM-001..004.)
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit

@Suite("Images")
final class ImageBehaviors: VOKTestCase {

	/// Two different one-pixel pictures.
	static let red = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+M8AAAMEAYEXwj8AAAAASUVORK5CYII=")!
	static let blue = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==")!

	/// The attachments shown in a piece of row text.
	private func attachmentCount(in text: NSAttributedString?) -> Int {
		guard let text else { return 0 }
		var count = 0
		text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, _ in
			if value is NSTextAttachment { count += 1 }
		}
		return count
	}

	private func opml(_ rows: String) -> Data {
		Data("<?xml version=\"1.0\"?><opml version=\"2.0\"><head><title>Pictures</title></head><body>\(rows)</body></opml>".utf8)
	}

	@Test("IM-005 Duplicating or pasting a row gives the new row its own copy of the row's images")
	func im005() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Picture
			- Other
			""")
		defer { deleteAccountManager(accountManager) }
		let original = try outline.row(titled: "Picture")
		_ = try attachImage(Self.red, toRowTitled: "Picture", in: outline)

		DuplicateRowCommand(actionName: "Duplicate Rows", undoManager: undoManager, delegate: self, outline: outline, rows: [original]).execute()
		PasteRowCommand(actionName: "Paste", undoManager: undoManager, delegate: self, outline: outline,
						rowGroups: [RowGroup(original)], afterRow: try outline.row(titled: "Other"), childRowIndent: true).execute()

		let pictureRows = outline.rows.filter { $0.topic?.string.replacingOccurrences(of: "\u{FFFC}", with: "") == "Picture" }
		#expect(pictureRows.count == 3)
		for row in pictureRows {
			#expect(outline.findImages(rowID: row.id)?.compactMap(\.data) == [Self.red], "Every copy has the picture.")
		}
		let ids = pictureRows.flatMap { outline.findImages(rowID: $0.id) ?? [] }.map(\.id)
		#expect(Set(ids).count == 3, "Each copy has its own image, not the original's.")

		// Removing the picture from the original leaves the copies' alone.
		original.deleteImage(id: try #require(outline.findImages(rowID: original.id)?.first?.id))
		let copies = pictureRows.filter { $0 !== original }
		#expect(outline.findImages(rowID: original.id)?.isEmpty ?? true)
		#expect(copies.allSatisfy { outline.findImages(rowID: $0.id)?.count == 1 })
	}

	@Test("IM-007 An imported OPML or Markdown file with images attaches each one to its row, at the place it had in the text")
	func im007() async throws {
		let accountManager = buildAccountManager()
		defer { deleteAccountManager(accountManager) }
		let account = try #require(accountManager.localAccount)

		let fromOPML = try #require(try await account.importOPML(
			opml("<outline text=\"Before ![](red.png) after\"/><outline text=\"No picture\"/>"),
			tags: nil, images: ["red": Self.red]).outline)
		fromOPML.load()
		let picture = try #require(fromOPML.rows.first)
		#expect(picture.topic?.string.replacingOccurrences(of: "\u{FFFC}", with: "") == "Before  after")
		let image = try #require(fromOPML.findImages(rowID: picture.id)?.first)
		#expect(image.data == Self.red)
		#expect(image.offset == 7, "The picture sits after \"Before \".")
		#expect(attachmentCount(in: picture.topic) == 1)
		#expect(fromOPML.findImages(rowID: fromOPML.rows[1].id)?.isEmpty ?? true)

		let defaults = Outline.Defaults(ownerName: nil, ownerEmail: nil, ownerURL: nil, numberingStyle: .none, automaticallyCreateLinks: true,
										automaticallyChangeLinkTitles: true, checkSpellingWhileTyping: true, correctSpellingAutomatically: true)
		let fromMarkdown = try #require(try await account.importMarkdown(
			Data("* Item ![](blue.png)\n".utf8), defaults: defaults, tags: nil, images: ["blue": Self.blue]).outline)
		fromMarkdown.load()
		let item = try #require(fromMarkdown.rows.first)
		#expect(fromMarkdown.findImages(rowID: item.id)?.compactMap(\.data) == [Self.blue])
	}

	@Test("IM-008 A row's images in the topic and in the note are kept apart")
	func im008() async throws {
		let accountManager = buildAccountManager()
		defer { deleteAccountManager(accountManager) }
		let account = try #require(accountManager.localAccount)
		let outline = try #require(try await account.importOPML(
			opml("<outline text=\"Top ![](red.png)\" _note=\"Note ![](blue.png)\"/>"),
			tags: nil, images: ["red": Self.red, "blue": Self.blue]).outline)
		outline.load()
		outline.prepareForViewing()
		let row = try #require(outline.rows.first)

		let images = outline.findImages(rowID: row.id) ?? []
		#expect(images.count == 2)
		#expect(images.first { $0.isInNotes == false }?.data == Self.red)
		#expect(images.first { $0.isInNotes == true }?.data == Self.blue)
		#expect(attachmentCount(in: row.topic) == 1)
		#expect(attachmentCount(in: row.note) == 1)

		// Replacing the topic's text drops the topic's picture and keeps the note's.
		row.topic = NSAttributedString(string: "Plain topic")
		#expect(outline.findImages(rowID: row.id)?.compactMap(\.data) == [Self.blue])
		#expect(attachmentCount(in: row.note) == 1)

		// And the other way around.
		row.note = NSAttributedString(string: "Plain note")
		#expect(outline.findImages(rowID: row.id)?.isEmpty ?? true)
	}

}
