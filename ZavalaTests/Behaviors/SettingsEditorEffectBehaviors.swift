//
//  SettingsEditorEffectBehaviors.swift
//  ZavalaTests
//
//  ST-004, ST-005, ST-017, ST-018, ST-022, ST-024: what an open editor does when a setting changes. Each test opens an outline,
//  changes the setting, and measures the on-screen cells without reopening the outline.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Settings: effect on an open editor", .serialized)
struct SettingsEditorEffectBehaviors {

	private let outlineText = """
		- Alpha
		  - Alpha one
		    - Alpha deep
		- Bravo
		  > A note on Bravo
		"""

	@Test("ST-017 The editor uses a new editor width without reopening the outline: Normal and Wide are capped, Full Width fills the window")
	func st017() async throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }
		let harness = try await EditorHarness.open(outlineText)
		await harness.resizeWindow(width: 1400)
		let metrics = UIFontMetrics(forTextStyle: .body)

		for (width, expected) in [(EditorMaxWidth.normal, metrics.scaledValue(for: 700)),
								  (.wide, metrics.scaledValue(for: 900))] {
			AppDefaults.shared.editorMaxWidth = width
			try await harness.waitUntil("a row is \(expected) wide for \(width)") {
				(try? harness.rowCell("Alpha").frame.width) == expected
			}
		}

		AppDefaults.shared.editorMaxWidth = .fullWidth
		try await harness.waitUntil("a row fills the window") {
			(try? harness.rowCell("Alpha").frame.width ?? 0) ?? 0 > metrics.scaledValue(for: 900)
		}
		await harness.close()
	}

	@Test("ST-018 Changing Row Indent or Row Spacing re-lays out the open outline: each level steps in by 10, 13, or 16 pt, and the row's text sits higher in its cell for Small spacing than for Medium, and higher for Medium than for Large")
	func st018() async throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }
		let harness = try await EditorHarness.open(outlineText)

		func topicX(_ title: String) throws -> CGFloat {
			let cell = try harness.rowCell(title)
			let view = try #require(cell.topicTextView)
			return view.convert(CGPoint.zero, to: harness.editor.collectionView).x
		}

		for (size, step) in [(DefaultsSize.small, CGFloat(10)), (.medium, 13), (.large, 16)] {
			AppDefaults.shared.rowIndentSize = size
			try await harness.waitUntil("each level steps in by \(step) for \(size)") {
				guard let a = try? topicX("Alpha"), let b = try? topicX("Alpha one"), let c = try? topicX("Alpha deep") else { return false }
				return b - a == step && c - b == step
			}
		}

		// Spacing doesn't change a row's height. It moves the text up inside the row, which is what lets the
		// row's highlight reach further above and below the text.
		func topicOffset() throws -> CGFloat {
			let cell = try harness.rowCell("Alpha")
			let view = try #require(cell.topicTextView)
			return view.convert(CGPoint.zero, to: cell).y
		}
		var offsets = [DefaultsSize: CGFloat]()
		var previous = try topicOffset()
		for size in DefaultsSize.allCases {
			AppDefaults.shared.rowSpacingSize = size
			try await harness.waitUntil("the text moved for \(size) spacing") { (try? topicOffset()) != previous }
			previous = try topicOffset()
			offsets[size] = previous
		}
		let small = try #require(offsets[.small]), medium = try #require(offsets[.medium]), large = try #require(offsets[.large])
		#expect(small < medium && medium < large, "text offsets: small \(small), medium \(medium), large \(large)")
		await harness.close()
	}

	@Test("ST-024 An open outline's text is drawn in a new font setting without reopening it: topic size, note size, and deeper levels")
	func st024() async throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }
		let harness = try await EditorHarness.open(outlineText)

		func topicFont(_ title: String) throws -> UIFont? {
			try harness.rowCell(title).topicTextView?.font
		}
		func noteFont(_ title: String) throws -> UIFont? {
			try harness.rowCell(title).noteTextView?.font
		}
		let before = try #require(try topicFont("Alpha")).pointSize

		var fonts = try #require(AppDefaults.shared.outlineFonts)
		fonts.rowFontConfigs[.rowTopic(1)]?.size = 22
		fonts.rowFontConfigs[.rowNote(1)]?.size = 19
		fonts.rowFontConfigs[.rowTopic(2)] = OutlineFontConfig(name: "Helvetica Neue", size: 17, color: .primaryText)
		AppDefaults.shared.outlineFonts = fonts

		try await harness.waitUntil("the top-level topics are drawn at 22 pt (they were \(before))") {
			(try? topicFont("Alpha")?.pointSize) == 22
		}
		#expect(try topicFont("Bravo")?.pointSize == 22)
		#expect(try noteFont("Bravo")?.pointSize == 19)
		// Level 2 has its own font; level 3 has none, so it uses level 2's.
		#expect(try topicFont("Alpha one")?.pointSize == 17)
		#expect(try topicFont("Alpha deep")?.pointSize == 17)
		await harness.close()
	}

	// MARK: Dialogs and scrolling

	/// Taps a button in an alert the way a click does, by running the action's handler.
	private func tap(_ title: String, in alert: UIAlertController?, sourceLocation: SourceLocation = #_sourceLocation) throws {
		let action = try #require(alert?.actions.first { $0.title == title }, "No \"\(title)\" button", sourceLocation: sourceLocation)
		typealias Handler = @convention(block) (UIAlertAction) -> Void
		// A button with no handler (Cancel) does nothing when tapped.
		guard let block = action.value(forKey: "handler") else { return }
		unsafeBitCast(block as AnyObject, to: Handler.self)(action)
	}

	private let completedOutline = """
		- Alpha
		- [x] Bravo
		- Charlie
		- [x] Delta
		"""

	@Test("ST-022 Delete Completed Rows asks first when confirmation is on: Cancel deletes nothing, Delete once deletes and keeps asking, Always delete deletes and stops asking")
	func st022() async throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		func ask(_ harness: EditorHarness) async throws -> UIAlertController? {
			try await harness.placeCursor(in: "Alpha", at: 0)
			harness.editor.deleteCompletedRows(nil)
			try await harness.waitUntil("the question is on screen") { harness.editor.presentedViewController is UIAlertController }
			return harness.editor.presentedViewController as? UIAlertController
		}

		// Cancel
		var harness = try await EditorHarness.open(completedOutline)
		var alert = try await ask(harness)
		#expect(alert?.title == String.deleteCompletedRowsTitle)
		try tap(String.cancelControlLabel, in: alert)
		harness.editor.dismiss(animated: false)
		expectOutline(harness.outline, completedOutline)
		#expect(AppDefaults.shared.confirmDeleteCompletedRows)
		await harness.close()

		// Delete once
		harness = try await EditorHarness.open(completedOutline)
		alert = try await ask(harness)
		try tap(String.deleteOnceControlLabel, in: alert)
		harness.editor.dismiss(animated: false)
		expectOutline(harness.outline, """
			- Alpha
			- Charlie
			""")
		#expect(AppDefaults.shared.confirmDeleteCompletedRows, "Delete once must keep asking")
		await harness.close()

		// Always delete
		harness = try await EditorHarness.open(completedOutline)
		alert = try await ask(harness)
		try tap(String.deleteAlwaysControlLabel, in: alert)
		harness.editor.dismiss(animated: false)
		expectOutline(harness.outline, """
			- Alpha
			- Charlie
			""")
		#expect(!AppDefaults.shared.confirmDeleteCompletedRows)
		await harness.close()

		// With confirmation off, the next time deletes without asking.
		harness = try await EditorHarness.open(completedOutline)
		try await harness.placeCursor(in: "Alpha", at: 0)
		harness.editor.deleteCompletedRows(nil)
		await harness.settle()
		#expect(harness.editor.presentedViewController == nil)
		expectOutline(harness.outline, """
			- Alpha
			- Charlie
			""")
		await harness.close()
	}

	private var longOutline: String {
		(1...40).map { "- Row \($0)" }.joined(separator: "\n")
	}

	/// Where the cursor's line sits in the editor, measured against the part of it the software keyboard leaves
	/// uncovered. That is what the editor centers the line in (`scrollToCenter` subtracts the keyboard's height);
	/// on the Mac there is no software keyboard, so it is the whole editor.
	private struct CursorPosition: CustomStringConvertible {
		let midY: CGFloat
		let uncoveredHeight: CGFloat
		var distanceFromCenter: CGFloat { midY - uncoveredHeight / 2 }
		var isVisible: Bool { midY > 0 && midY < uncoveredHeight }
		var description: String { "\(midY) of \(uncoveredHeight), \(distanceFromCenter) from the middle" }
	}

	private func cursorPosition(_ harness: EditorHarness, keyboardHeight: CGFloat,
								sourceLocation: SourceLocation = #_sourceLocation) throws -> CursorPosition {
		let collectionView = try #require(harness.editor.collectionView, sourceLocation: sourceLocation)
		let cursor = try #require(harness.cursor, sourceLocation: sourceLocation)
		let row = try #require(harness.outline.findRow(id: cursor.rowID), sourceLocation: sourceLocation)
		let cell = try harness.rowCell(row.topic?.string ?? "", sourceLocation: sourceLocation)
		let view = try #require(cell.topicTextView, sourceLocation: sourceLocation)
		let rect = try #require(view.cursorRect, sourceLocation: sourceLocation)
		let midY = view.convert(rect, to: collectionView).midY - collectionView.contentOffset.y
		return CursorPosition(midY: midY, uncoveredHeight: collectionView.visibleSize.height - keyboardHeight)
	}

	@Test("ST-004 Scroll mode Typewriter keeps the typing line vertically centered as the cursor moves; Normal only scrolls enough to keep it visible")
	func st004() async throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }
		AppDefaults.shared.disableEditorAnimations = true

		// On iPad the software keyboard covers the bottom of the editor and the editor centers the typing line in
		// what is left; on the Mac there is no keyboard and that is the whole editor.
		var keyboardHeight: CGFloat = 0
		let keyboardObserver = NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillChangeFrameNotification,
																	  object: nil, queue: .main) { note in
			guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else { return }
			let height = frame.cgRectValue.height
			MainActor.assumeIsolated { keyboardHeight = height }
		}
		defer { NotificationCenter.default.removeObserver(keyboardObserver) }

		let harness = try await EditorHarness.open(longOutline)
		let collectionView = try #require(harness.editor.collectionView)

		// The editor asks to scroll whenever the typing line moves. Sending that request here stands in for typing.
		// Putting the cursor in a row far down the outline leaves it at the near edge of the visible area, so Normal
		// has nothing left to do and Typewriter still has to lift the line to the middle. Don't set contentOffset by
		// hand to arrange that: on iPad it fights the scrolling the keyboard does as it appears.
		func scrollForCursor(in title: String) async throws -> CGFloat {
			try await harness.placeCursor(in: title, at: 0)
			try await Task.sleep(for: .milliseconds(500)) // the keyboard appears and moves the editor under it
			await harness.settle()
			let before = collectionView.contentOffset.y
			harness.editor.editorRowScrollIfNecessary()
			try await Task.sleep(for: .milliseconds(400)) // the scroll runs a moment after the request
			await harness.settle()
			return before
		}

		AppDefaults.shared.scrollMode = .normal
		let beforeNormal = try await scrollForCursor(in: "Row 18")
		let normal = try cursorPosition(harness, keyboardHeight: keyboardHeight)
		#expect(collectionView.contentOffset.y == beforeNormal, "Normal: the editor scrolled although the cursor was visible")
		#expect(normal.isVisible, "Normal: the cursor isn't visible (\(normal))")
		#expect(abs(normal.distanceFromCenter) > 100, "Normal: the cursor was moved to the middle (\(normal))")

		AppDefaults.shared.scrollMode = .typewriterCenter
		let beforeTypewriter = try await scrollForCursor(in: "Row 18")
		let typewriter = try cursorPosition(harness, keyboardHeight: keyboardHeight)
		#expect(collectionView.contentOffset.y != beforeTypewriter, "Typewriter: the editor didn't scroll")
		#expect(abs(typewriter.distanceFromCenter) < 30, "Typewriter: the cursor isn't in the middle (\(typewriter))")
		_ = try await scrollForCursor(in: "Row 20")
		let moved = try cursorPosition(harness, keyboardHeight: keyboardHeight)
		#expect(abs(moved.distanceFromCenter) < 30, "Typewriter: the cursor isn't in the middle after it moved (\(moved))")
		await harness.close()
	}

	@Test("ST-005 With animations disabled, centering the typing line happens instantly; with them on, it animates")
	func st005() async throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }
		AppDefaults.shared.scrollMode = .typewriterCenter
		let harness = try await EditorHarness.open(longOutline)
		let collectionView = try #require(harness.editor.collectionView)

		// Row 15 is already on screen, so the only scrolling is the centering. Watch the scroll view while it happens.
		func centeringAnimates(disabled: Bool) async throws -> (animated: Bool, moved: Bool) {
			AppDefaults.shared.disableEditorAnimations = disabled
			try await harness.placeCursor(in: "Row 15", at: 0)
			collectionView.contentOffset = .zero
			await harness.settle()
			collectionView.layer.removeAllAnimations()
			harness.editor.editorRowScrollIfNecessary()
			var animated = false
			for _ in 0..<150 {
				if !(collectionView.layer.animationKeys() ?? []).isEmpty { animated = true }
				try await Task.sleep(for: .milliseconds(4))
			}
			return (animated, collectionView.contentOffset.y > 0)
		}
		let off = try await centeringAnimates(disabled: true)
		#expect(off.moved && !off.animated, "animations disabled: it should jump (moved \(off.moved), animated \(off.animated))")
		let on = try await centeringAnimates(disabled: false)
		#expect(on.moved && on.animated, "animations on: it should animate (moved \(on.moved), animated \(on.animated))")
		await harness.close()
	}

	@Test("ST-025 With animations disabled, moving the cursor to the tag field and to a search result scrolls instantly; with them on, both animate (ZB-027: the search result scroll animates either way)")
	func st025() async throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }
		let harness = try await EditorHarness.open(longOutline)
		let collectionView = try #require(harness.editor.collectionView)

		/// Scrolls the editor down, runs `action`, and reports the offset right afterwards: an instant scroll has
		/// already arrived by then, an animated one has not started to move.
		func offsetAfter(_ action: () -> Void) async -> (before: CGFloat, right: CGFloat) {
			collectionView.setContentOffset(CGPoint(x: 0, y: 400), animated: false)
			await harness.settle()
			let before = collectionView.contentOffset.y
			action()
			let right = collectionView.contentOffset.y
			await harness.settle()
			await harness.settle()
			return (before, right)
		}

		for disabled in [true, false] {
			AppDefaults.shared.disableEditorAnimations = disabled

			// Down arrow's counterpart: the title's Return moves to the tag field at the top of the editor.
			let tag = await offsetAfter { harness.editor.editorTitleMoveToTagInput() }
			if disabled {
				#expect(tag.right < tag.before, "animations disabled: the tag field scroll should jump (\(tag))")
			} else {
				#expect(tag.right == tag.before, "animations on: the tag field scroll should animate (\(tag))")
			}

			// Every row matches, so the results list is as long as the outline and the current result can be
			// scrolled to.
			EditorFindSession(delegate: harness.editor).performSearch(query: "Row", options: nil)
			await harness.settle()
			let search = await offsetAfter { harness.outline.nextSearchResult() }
			if disabled {
				withKnownIssue("ZB-027 Scrolling to a search result animates even when animations are disabled") {
					#expect(search.right < search.before, "animations disabled: the search result scroll should jump (\(search))")
				}
			} else {
				#expect(search.right == search.before, "animations on: the search result scroll should animate (\(search))")
			}
			harness.outline.endSearching()
			await harness.settle()
		}
		await harness.close()
	}

}
