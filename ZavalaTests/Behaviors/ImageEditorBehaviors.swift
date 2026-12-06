//
//  ImageEditorBehaviors.swift
//  ZavalaTests
//
//  IM-001..004: pictures in a row's text, in an open editor. Insert Image asks the system picker for a picture, so
//  the tests start where the picker's result does: the text view's own "replace these characters with an image".
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Images in rows", .serialized)
struct ImageEditorBehaviors {

	private func picture(_ color: UIColor = .red) -> UIImage {
		UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
			color.setFill()
			context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
		}
	}

	/// What Insert Image does with the chosen picture: it replaces the selection of the focused text with it.
	private func insertPicture(_ editor: EditorHarness, _ color: UIColor = .red, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let textView = try #require(editor.focusedTextView as? EditorRowTextView, "No row text has keyboard focus", sourceLocation: sourceLocation)
		textView.replaceCharacters(textView.selectedRange, withImage: picture(color))
		await editor.settle()
		try await editor.commitTyping(sourceLocation: sourceLocation)
	}

	/// The offsets of the pictures in a row's saved images, in the topic or in the note.
	private func offsets(_ editor: EditorHarness, _ row: Row, inNotes: Bool = false) throws -> [Int] {
		return (editor.outline.findImages(rowID: row.id) ?? []).filter { ($0.isInNotes ?? false) == inNotes }.compactMap(\.offset).sorted()
	}

	private func saved(_ editor: EditorHarness, _ row: Row, inNotes: Bool = false) -> [Int] {
		(try? offsets(editor, row, inNotes: inNotes)) ?? [-1]
	}

	/// The offsets of the pictures shown in the focused text.
	private func shownOffsets(_ editor: EditorHarness) -> [Int] {
		guard let text = (editor.focusedTextView as? EditorRowTextView)?.attributedText else { return [] }
		var found = [Int]()
		text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, range, _ in
			if value is ImageTextAttachment { found.append(range.location) }
		}
		return found
	}

	@Test("IM-001 Insert Image adds one picture to the current row, topic or note, at the cursor, and it stays in the saved row")
	func im001() async throws {
		let editor = try await EditorHarness.open("""
			- Alpha
			  > A note
			- Bravo
			""")
		let alpha = try editor.outline.row(titled: "Alpha")
		let bravo = try editor.outline.row(titled: "Bravo")
		try await editor.placeCursor(in: "Alpha", at: 2)
		try await insertPicture(editor)
		#expect(shownOffsets(editor) == [2])
		#expect(saved(editor, alpha) == [2])
		#expect(saved(editor, bravo) == [])

		// The saved row builds its text with the picture at the same place.
		let text = try #require(alpha.topic?.string)
		#expect(Array(text.unicodeScalars)[2] == "\u{FFFC}")
		#expect(text.replacingOccurrences(of: "\u{FFFC}", with: "") == "Alpha")

		// In the note.
		editor.editor.collectionView.layoutIfNeeded()
		let alphaIndex = try #require(alpha.shadowTableIndex)
		let alphaCell = try #require(editor.editor.collectionView.cellForItem(at: IndexPath(row: alphaIndex, section: Outline.Section.rows.rawValue)) as? EditorRowViewCell)
		let noteView = try #require(alphaCell.noteTextView)
		noteView.becomeFirstResponder()
		await editor.settle()
		noteView.selectedRange = NSRange(location: 3, length: 0)
		try await insertPicture(editor)
		#expect(saved(editor, alpha, inNotes: true) == [3])
		#expect(saved(editor, alpha) == [2], "The topic's picture is unchanged.")
		await editor.close()
	}

	@Test("IM-002 A picture keeps its place in the text when the text before it is edited")
	func im002() async throws {
		let editor = try await EditorHarness.open("""
			- Alpha
			""")
		let alpha = try editor.outline.row(titled: "Alpha")
		try await editor.placeCursor(in: "Alpha", at: 3)
		try await insertPicture(editor)
		#expect(saved(editor, alpha) == [3])

		try await moveCursor(editor, alpha, to: 0)
		try await editor.type("XY")
		try await editor.commitTyping()
		#expect(shownOffsets(editor) == [5], "Two characters were typed before it.")
		#expect(saved(editor, alpha) == [5])

		try await moveCursor(editor, alpha, to: 1)
		try await editor.deleteBackward()
		try await editor.commitTyping()
		#expect(saved(editor, alpha) == [4], "One character was deleted before it.")
		await editor.close()
	}

	@Test("IM-003 Deleting a picture's character removes the picture")
	func im003() async throws {
		let editor = try await EditorHarness.open("""
			- Alpha
			""")
		let alpha = try editor.outline.row(titled: "Alpha")
		try await editor.placeCursor(in: "Alpha", at: 2)
		try await insertPicture(editor)
		#expect(saved(editor, alpha) == [2])

		// The cursor is just after the picture; Delete removes it.
		try await editor.deleteBackward()
		try await editor.commitTyping()
		#expect(shownOffsets(editor) == [])
		#expect(saved(editor, alpha) == [])
		#expect(alpha.topic?.string == "Alpha")
		await editor.close()
	}

	@Test("IM-004 Undo and redo of inserting or deleting a picture put it back or take it away at the same place")
	func im004() async throws {
		let editor = try await EditorHarness.open("""
			- Alpha
			""")
		let alpha = try editor.outline.row(titled: "Alpha")
		try await editor.placeCursor(in: "Alpha", at: 2)
		try await insertPicture(editor)
		#expect(saved(editor, alpha) == [2])

		try await undo(editor)
		#expect(saved(editor, alpha) == [])
		#expect(shownOffsets(editor) == [])
		try await redo(editor)
		#expect(saved(editor, alpha) == [2])
		#expect(shownOffsets(editor) == [2])

		// Delete it, undo restores it in the same place, redo removes it again.
		try await editor.deleteBackward()
		try await editor.commitTyping()
		#expect(saved(editor, alpha) == [])
		try await undo(editor)
		#expect(saved(editor, alpha) == [2])
		#expect(shownOffsets(editor) == [2])
		try await redo(editor)
		#expect(saved(editor, alpha) == [])
		await editor.close()
	}

	/// Puts the cursor in a row's topic, for a row whose text now has a picture in it.
	private func moveCursor(_ editor: EditorHarness, _ row: Row, to offset: Int) async throws {
		editor.editor.restoreCursorPosition(CursorCoordinates(rowID: row.id, isInNotes: false, selection: NSRange(location: offset, length: 0)))
		try await editor.waitUntil("the cursor is at \(offset)") { editor.cursor?.rowID == row.id && editor.cursor?.selection.location == offset }
		await editor.settle()
	}

	/// Undo and redo with the editor's undo manager, where the outline's text changes are recorded.
	private func undo(_ editor: EditorHarness) async throws {
		let manager = try #require(editor.editor.undoManager)
		manager.undo()
		await editor.settle()
	}

	private func redo(_ editor: EditorHarness) async throws {
		let manager = try #require(editor.editor.undoManager)
		manager.redo()
		await editor.settle()
	}
}
