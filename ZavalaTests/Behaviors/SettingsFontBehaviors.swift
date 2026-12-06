//
//  SettingsFontBehaviors.swift
//  ZavalaTests
//
//  ST-012 … ST-014: the font settings. The default set, adding and deleting levels, and the rebuilt font lookup.
//  The Restore Defaults confirmation and what the editor draws are separate rows (ST-023, ST-024).
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Settings: fonts", .serialized)
struct SettingsFontBehaviors {

	private func currentFonts() throws -> OutlineFontDefaults {
		try #require(AppDefaults.shared.outlineFonts)
	}

	@Test("ST-012 The default fonts are Zavala's built-in set: title, tags, backlinks, and level 1 of numbering, topic, and note; changing one makes the settings differ from the defaults")
	func st012() throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		let fonts = try currentFonts()
		let fields = fonts.sortedFields
		#expect(fields == [.title, .tags, .rowNumbering(1), .rowTopic(1), .rowNote(1), .backlinks])
		for field in fields {
			#expect(fonts.rowFontConfigs[field]?.name == "Helvetica Neue")
		}
		// The built-in sizes are per platform (OutlineFontDefaults.defaults): iOS is larger across the board.
		#if targetEnvironment(macCatalyst) || canImport(AppKit)
		let expectedSizes: [OutlineFontField: Int] = [.title: 26, .tags: 11, .rowNumbering(1): 14,
													  .rowTopic(1): 14, .rowNote(1): 13, .backlinks: 12]
		#else
		let expectedSizes: [OutlineFontField: Int] = [.title: 34, .tags: 14, .rowNumbering(1): 17,
													  .rowTopic(1): 17, .rowNote(1): 16, .backlinks: 14]
		#endif
		for field in fields {
			#expect(fonts.rowFontConfigs[field]?.size == expectedSizes[field], "\(field)")
		}
		#expect(fonts.rowFontConfigs[.rowTopic(1)]?.color == .primaryText)
		#expect(fonts.rowFontConfigs[.rowNote(1)]?.color == .secondaryText)

		// The Restore Defaults button is disabled exactly while the saved fonts equal the defaults, so on a fresh
		// install, with nothing changed, they should be equal. They aren't: the first-launch colour upgrade turns
		// the numbering colour from secondary to primary. Every other field matches.
		let defaults = OutlineFontDefaults.defaults
		for field in fields where field != .rowNumbering(1) {
			#expect(fonts.rowFontConfigs[field] == defaults.rowFontConfigs[field], "\(field)")
		}
		#expect(fonts.rowFontConfigs[.rowNumbering(1)]?.size == defaults.rowFontConfigs[.rowNumbering(1)]?.size)
		let sameAsDefaults = fonts == defaults
		withKnownIssue("ZB-015 A fresh install's fonts differ from the defaults (numbering colour), so Restore Defaults is enabled") {
			#expect(sameAsDefaults)
		}
		var changed = fonts
		changed.rowFontConfigs[.rowTopic(1)]?.size = 20
		AppDefaults.shared.outlineFonts = changed
		#expect(AppDefaults.shared.outlineFonts != OutlineFontDefaults.defaults)
		AppDefaults.shared.outlineFonts = OutlineFontDefaults.defaults
		#expect(AppDefaults.shared.outlineFonts == OutlineFontDefaults.defaults)
	}

	@Test("ST-013 Fonts can have a level added for numbering, topics, or notes; only the deepest added level can be deleted, and level 1 of each can't be")
	func st013() throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		// Each add menu entry offers the next level, starting from a copy of the deepest one.
		var fonts = try currentFonts()
		for _ in 1...2 {
			for next in [fonts.nextNumberingDefault, fonts.nextTopicDefault, fonts.nextNoteDefault] {
				let (field, config) = try #require(next)
				fonts.rowFontConfigs[field] = config
			}
		}
		fonts.rowFontConfigs[.rowTopic(3)]?.size = 30
		AppDefaults.shared.outlineFonts = fonts
		// The list shows title and tags first, backlinks last, and each kind's levels in order.
		let sorted = try currentFonts().sortedFields
		#expect(sorted.count == 12)
		#expect(Array(sorted.prefix(2)) == [.title, .tags])
		#expect(sorted.last == .backlinks)
		#expect(sorted.filter { if case .rowNumbering = $0 { true } else { false } } == [.rowNumbering(1), .rowNumbering(2), .rowNumbering(3)])
		#expect(sorted.filter { if case .rowTopic = $0 { true } else { false } } == [.rowTopic(1), .rowTopic(2), .rowTopic(3)])
		#expect(sorted.filter { if case .rowNote = $0 { true } else { false } } == [.rowNote(1), .rowNote(2), .rowNote(3)])
		// Numbering level n+1 and note level n share a display order, so the list can't put them in a fixed order.
		let orders = sorted.map(\.displayOrder)
		withKnownIssue("ZB-016 Two font fields share a display order, so their order in the list isn't fixed") {
			#expect(Set(orders).count == orders.count)
		}
		#expect(try currentFonts().rowFontConfigs[.rowNote(3)] == OutlineFontDefaults.defaults.rowFontConfigs[.rowNote(1)])
		#expect(try currentFonts().rowFontConfigs[.rowTopic(3)]?.size == 30)

		// Only the deepest level of each kind can be deleted. Nothing else can.
		let model = SettingsFontsViewModel()
		for field in [OutlineFontField.title, .tags, .backlinks, .rowNumbering(1), .rowTopic(1), .rowNote(1),
					  .rowNumbering(2), .rowTopic(2), .rowNote(2)] {
			#expect(model.deleteUnavailable(field), "\(field) must not be deletable")
		}
		for field in [OutlineFontField.rowNumbering(3), .rowTopic(3), .rowNote(3)] {
			#expect(!model.deleteUnavailable(field), "\(field) must be deletable")
		}

		// Deleting the deepest topic level makes level 2 the deepest.
		let index = try #require(model.fieldConfigs.firstIndex { $0.0 == .rowTopic(3) })
		model.delete(at: IndexSet(integer: index))
		let after = try currentFonts()
		#expect(after.rowFontConfigs[.rowTopic(3)] == nil)
		#expect(after.rowFontConfigs[.rowTopic(2)] != nil)
		#expect(after.rowFontConfigs[.rowNote(3)] != nil)
		#expect(after.deepestTopicLevel == 2)
	}

	@Test("ST-014 A changed font setting changes the fonts the editor looks up without reopening the outline; rows deeper than the last configured level use the last level's font")
	func st014() async throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		let cache = OutlineFontCache.shared
		// The cache listens for changes to the settings and rebuilds on a later turn of the main loop.
		func waitForTopicSize(_ size: CGFloat) async -> Bool {
			for _ in 0..<100 {
				if cache.topicFont(level: 0).pointSize == size { return true }
				try? await Task.sleep(for: .milliseconds(50))
			}
			return false
		}
		_ = await waitForTopicSize(14)

		var fonts = try currentFonts()
		fonts.rowFontConfigs[.rowTopic(1)]?.size = 20
		AppDefaults.shared.outlineFonts = fonts
		#expect(await waitForTopicSize(20), "the font lookup never picked up the new size")
		#expect(cache.topicFont(level: 1).pointSize == 20, "rows deeper than the last level use the last level's font")
		#expect(cache.topicFont(level: 6).pointSize == 20)

		// A second level has its own size, and deeper rows now follow it.
		fonts.rowFontConfigs[.rowTopic(2)] = OutlineFontConfig(name: "Helvetica Neue", size: 18, color: .primaryText)
		AppDefaults.shared.outlineFonts = fonts
		#expect(await waitForTopicSize(20))
		for _ in 0..<100 where cache.topicFont(level: 1).pointSize != 18 {
			try await Task.sleep(for: .milliseconds(50))
		}
		#expect(cache.topicFont(level: 0).pointSize == 20)
		#expect(cache.topicFont(level: 1).pointSize == 18)
		#expect(cache.topicFont(level: 6).pointSize == 18)
	}

}
