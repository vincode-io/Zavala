//
//  NumberingEditorBehaviors.swift
//  ZavalaTests
//
//  NM-002, NM-003, NM-005: the numbers an open editor draws beside its rows. What number a row has is L1
//  (NumberingBehaviors); these read the number label in each row's cell, so they catch a cell that wasn't
//  reloaded after the outline changed.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Numbering in the editor", .serialized)
struct NumberingEditorBehaviors {

	/// The number label of a row's cell, which only sits in the cell while the outline is numbered.
	private func numberLabel(_ editor: EditorHarness, at index: Int) -> EditorRowNumberingLabel? {
		let path = IndexPath(row: index, section: Outline.Section.rows.rawValue)
		let cell = editor.editor.collectionView.cellForItem(at: path) as? EditorRowViewCell
		return (cell?.contentView as? EditorRowContentView)?.numberingLabel
	}

	/// The number each visible row's cell shows, in order. A row whose cell has no number label shows "-".
	private func shownNumbers(_ editor: EditorHarness) -> [String] {
		(0..<(editor.outline.shadowTable?.count ?? 0)).map { index in
			guard let label = numberLabel(editor, at: index), label.superview != nil else { return "-" }
			return label.attributedText?.string ?? "-"
		}
	}

	private func expectShown(_ editor: EditorHarness, _ expected: [String], _ step: String,
							 sourceLocation: SourceLocation = #_sourceLocation) async throws {
		try? await editor.waitUntil("the rows show \(expected) \(step)", timeout: .seconds(2), sourceLocation: sourceLocation) {
			shownNumbers(editor) == expected
		}
		#expect(shownNumbers(editor) == expected, "after \(step)", sourceLocation: sourceLocation)
	}

	@Test("NM-002 The numbers on screen follow the outline as rows are moved, inserted, indented, and deleted")
	func nm002() async throws {
		let editor = try await EditorHarness.open("""
			- Alpha
			  - A one
			  - A two
			- Bravo
			  - B one
			- Charlie
			""")
		editor.outline.numberingStyle = .decimal
		try await expectShown(editor, ["1.", "1.1.", "1.2.", "2.", "2.1.", "3."], "turning on Decimal numbering")

		// Alpha has two children and Bravo one, so moving Bravo up changes which number each position shows.
		try await editor.placeCursor(in: "Bravo", at: 0)
		try await editor.pressMenu(UIKeyCommand.inputUpArrow, [.control, .command])
		#expect(editor.visibleTitles == ["Bravo", "B one", "Alpha", "A one", "A two", "Charlie"])
		try await expectShown(editor, ["1.", "1.1.", "2.", "2.1.", "2.2.", "3."], "moving Bravo up")

		try await editor.placeCursor(in: "Charlie", at: 0)
		try await editor.press("\t")
		#expect(editor.visibleTitles == ["Bravo", "B one", "Alpha", "A one", "A two", "Charlie"])
		try await expectShown(editor, ["1.", "1.1.", "2.", "2.1.", "2.2.", "2.3."], "indenting Charlie under Alpha")

		try await editor.placeCursor(in: "A one", at: 5)
		try await editor.type("\n")
		#expect(editor.visibleTitles.count == 7)
		try await expectShown(editor, ["1.", "1.1.", "2.", "2.1.", "2.2.", "2.3.", "2.4."], "adding a row after A one")

		try await editor.placeCursor(in: "Bravo", at: 0)
		try await editor.pressMenu(UIKeyCommand.inputDelete, [.shift, .command])
		#expect(editor.visibleTitles.first == "Alpha")
		try await expectShown(editor, ["1.", "1.1.", "1.2.", "1.3.", "1.4."], "deleting Bravo and its child")

		await editor.close()
	}

	@Test("NM-003 Each outline has its own numbering style, and changing it redraws the open outline's rows at once")
	func nm003() async throws {
		let editor = try await EditorHarness.open("""
			- Alpha
			  - A one
			- Bravo
			""")
		let account = try #require(appDelegate.accountManager.localAccount)
		let other = account.createOutline(title: "NM3 other")
		defer { account.deleteDocument(other) }
		let otherOutline = try #require(other.outline)

		#expect((editor.outline.numberingStyle ?? Outline.NumberingStyle.none) == Outline.NumberingStyle.none, "an outline starts unnumbered")
		try await expectShown(editor, ["-", "-", "-"], "opening an outline with no numbering")

		editor.outline.numberingStyle = .simple
		try await expectShown(editor, ["1.", "1.", "2."], "choosing Simple")
		editor.outline.numberingStyle = .legal
		try await expectShown(editor, ["I.", "A.", "II."], "choosing Legal")

		// Another outline's style is its own: changing it leaves this one as it was.
		#expect((otherOutline.numberingStyle ?? Outline.NumberingStyle.none) == Outline.NumberingStyle.none, "the other outline didn't take this one's style")
		otherOutline.numberingStyle = .decimal
		await editor.settle()
		#expect(editor.outline.numberingStyle == .legal)
		try await expectShown(editor, ["I.", "A.", "II."], "changing another outline's style")

		editor.outline.numberingStyle = Outline.NumberingStyle.none
		try await expectShown(editor, ["-", "-", "-"], "choosing None")
		#expect(otherOutline.numberingStyle == .decimal)
		await editor.close()
	}

	@Test("NM-005 The number beside a row is drawn in the Settings numbering font for the row's level, and follows a change to it")
	func nm005() async throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }
		let editor = try await EditorHarness.open("""
			- Alpha
			  - A one
			    - A deep
			""")
		editor.outline.numberingStyle = .simple

		func size(_ index: Int) -> CGFloat? {
			guard let text = numberLabel(editor, at: index)?.attributedText, text.length > 0 else { return nil }
			return (text.attribute(.font, at: 0, effectiveRange: nil) as? UIFont)?.pointSize
		}
		let topicSize = try #require(try editor.rowCell("Alpha").topicTextView?.font?.pointSize)

		var fonts = try #require(AppDefaults.shared.outlineFonts)
		fonts.rowFontConfigs[.rowNumbering(1)]?.size = 23
		fonts.rowFontConfigs[.rowNumbering(2)] = OutlineFontConfig(name: "Helvetica Neue", size: 12, color: .primaryText)
		AppDefaults.shared.outlineFonts = fonts

		try await editor.waitUntil("the top-level number is drawn at 23 pt") { size(0) == 23 }
		#expect(size(1) == 12, "level 2 has its own numbering font")
		#expect(size(2) == 12, "level 3 has none, so it uses level 2's")
		#expect(topicSize != 23, "the numbering font is a setting of its own, not the topic font")
		await editor.close()
	}
}
