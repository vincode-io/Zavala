//
//  ZoomEditorBehaviors.swift
//  ZavalaTests
//
//  ZM-001..004: View > Zoom In, Zoom Out, and Actual Size, measured on the text drawn in open editors.
//  Zoom In and Zoom Out are pressed as their menu shortcuts (Cmd-> and Cmd-<); Actual Size has no shortcut,
//  so it is sent as the menu command's action.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Text zoom", .serialized)
struct ZoomEditorBehaviors {

	private let outlineText = """
		- Alpha
		  > A note on Alpha
		- Bravo
		"""

	/// The point sizes of the text drawn in an editor.
	private struct Sizes: Equatable, CustomStringConvertible {
		var title: CGFloat
		var numbering: CGFloat
		var topic: CGFloat
		var note: CGFloat

		var description: String { "title \(title), numbering \(numbering), topic \(topic), note \(note)" }

		/// These sizes with every one moved by `zoom` points, but never below 1 point.
		func zoomed(by zoom: Int) -> Sizes {
			Sizes(title: max(title + CGFloat(zoom), 1), numbering: max(numbering + CGFloat(zoom), 1),
				  topic: max(topic + CGFloat(zoom), 1), note: max(note + CGFloat(zoom), 1))
		}
	}

	/// Opens an editor with numbering on, so that the numbering is drawn as well.
	private func open() async throws -> EditorHarness {
		SettingsFixture.freshInstall()
		let harness = try await EditorHarness.open(outlineText)
		harness.outline.numberingStyle = .simple
		try await harness.waitUntil("the rows show their numbers") {
			((try? harness.rowCell("Alpha").contentView as? EditorRowContentView)??.numberingLabel.text ?? "") == "1."
		}
		return harness
	}

	private func sizes(_ harness: EditorHarness) throws -> Sizes {
		let cell = try harness.rowCell("Alpha")
		let content = try #require(cell.contentView as? EditorRowContentView)
		return Sizes(title: try #require(harness.titleFont).pointSize,
					 numbering: try #require(content.numberingLabel.font).pointSize,
					 topic: try #require(cell.topicTextView?.font).pointSize,
					 note: try #require(cell.noteTextView?.font).pointSize)
	}

	private func zoomIn(_ harness: EditorHarness, times: Int = 1) async throws {
		for _ in 0..<times { try await harness.pressMenu(">", [.command]) }
	}

	private func zoomOut(_ harness: EditorHarness, times: Int = 1) async throws {
		for _ in 0..<times { try await harness.pressMenu("<", [.command]) }
	}

	private func actualSize(_ harness: EditorHarness) async {
		UIApplication.shared.sendAction(.actualSize, to: nil, from: nil, for: nil)
		await harness.settle()
	}

	/// Waits until the editor draws the expected sizes, then checks them.
	private func expectSizes(_ expected: Sizes, in harness: EditorHarness, _ what: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		try await harness.waitUntil("the text is drawn at \(expected) (\(what))", sourceLocation: sourceLocation) {
			(try? sizes(harness)) == expected
		}
		#expect(try sizes(harness) == expected, Comment(rawValue: what), sourceLocation: sourceLocation)
	}

	@Test("ZM-001 Zoom In and Zoom Out make the text one point bigger or smaller each time, and Actual Size goes back to the normal size")
	func zm001() async throws {
		let harness = try await open()
		defer { SettingsFixture.freshInstall() }
		let normal = try sizes(harness)

		try await zoomIn(harness)
		try await expectSizes(normal.zoomed(by: 1), in: harness, "after one Zoom In")
		try await zoomIn(harness)
		try await expectSizes(normal.zoomed(by: 2), in: harness, "after two Zoom Ins")
		try await zoomOut(harness)
		try await expectSizes(normal.zoomed(by: 1), in: harness, "after a Zoom Out")
		try await zoomOut(harness, times: 3)
		try await expectSizes(normal.zoomed(by: -2), in: harness, "after three more Zoom Outs")

		await actualSize(harness)
		try await expectSizes(normal, in: harness, "after Actual Size")
		await harness.close()
	}

	@Test("ZM-002 Zoomed text never goes below 1 point, however far it is zoomed out")
	func zm002() async throws {
		let harness = try await open()
		defer { SettingsFixture.freshInstall() }
		let normal = try sizes(harness)
		let topic = Int(normal.topic)

		// One point above, exactly at, and one point below the zoom that would make the topic text 0.
		try await zoomOut(harness, times: topic - 1)
		try await expectSizes(normal.zoomed(by: -(topic - 1)), in: harness, "one point above the floor")
		try await zoomOut(harness)
		try await expectSizes(normal.zoomed(by: -topic), in: harness, "at the floor")
		try await zoomOut(harness)
		try await expectSizes(normal.zoomed(by: -(topic + 1)), in: harness, "below the floor")
		#expect(try sizes(harness).topic == 1)

		// Far out, every size is 1 point, and the zoom keeps counting, so it takes as many Zoom Ins to come back.
		let farOut = Int(max(normal.title, normal.note, normal.numbering)) + 2
		try await zoomOut(harness, times: farOut - topic - 1)
		try await expectSizes(Sizes(title: 1, numbering: 1, topic: 1, note: 1), in: harness, "far below the floor")
		#expect(AppDefaults.shared.textZoom == -farOut)
		try await zoomIn(harness)
		try await expectSizes(Sizes(title: 1, numbering: 1, topic: 1, note: 1), in: harness, "one Zoom In from far below the floor")
		await harness.close()
	}

	@Test("ZM-003 Zoom changes the title, tags, numbering, topic, note, and backlinks text, in every open window")
	func zm003() async throws {
		let first = try await open()
		defer { SettingsFixture.freshInstall() }
		let second = try await EditorHarness.open("""
			- Charlie
			  > A note on Charlie
			""")
		second.outline.numberingStyle = .simple
		let normal = try sizes(first)
		let cache = OutlineFontCache.shared
		let normalTag = cache.tagFont.pointSize
		let normalBacklink = cache.backlinkFont.pointSize

		try await zoomIn(first, times: 3)

		try await expectSizes(normal.zoomed(by: 3), in: first, "first window")
		try await second.waitUntil("the second window's text is zoomed too") {
			second.titleFont?.pointSize == normal.title + 3
				&& (try? second.rowCell("Charlie").topicTextView?.font?.pointSize) == normal.topic + 3
				&& (try? second.rowCell("Charlie").noteTextView?.font?.pointSize) == normal.note + 3
		}
		#expect(try (second.rowCell("Charlie").contentView as? EditorRowContentView)?.numberingLabel.font.pointSize == normal.numbering + 3)
		#expect(cache.tagFont.pointSize == normalTag + 3, "The tags text is zoomed.")
		#expect(cache.backlinkFont.pointSize == normalBacklink + 3, "The backlinks text is zoomed.")
		await first.close()
		await second.close()
	}

	@Test("ZM-004 The zoom level is kept, and a new launch starts with it")
	func zm004() async throws {
		let harness = try await open()
		defer { SettingsFixture.freshInstall() }
		let normal = try sizes(harness)

		try await zoomIn(harness, times: 3)
		try await expectSizes(normal.zoomed(by: 3), in: harness, "zoomed in")
		#expect(AppDefaults.shared.textZoom == 3)
		// The zoom is in the settings store the app reads at launch, not only in memory.
		#expect(UserDefaults(suiteName: TestHost.defaultsSuiteName)?.integer(forKey: AppDefaults.Key.textZoom) == 3)

		// A new launch builds its fonts from the saved zoom.
		let launched = OutlineFontCache()
		#expect(launched.textZoom == 3)
		#expect(launched.topicFont(level: 0).pointSize == normal.topic + 3)
		#expect(launched.titleFont.pointSize == normal.title + 3)
		await harness.close()
	}

}
