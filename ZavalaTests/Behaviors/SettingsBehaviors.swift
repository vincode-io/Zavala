//
//  SettingsBehaviors.swift
//  ZavalaTests
//
//  ST-001 … ST-011, ST-016: what the settings are on a fresh install, and what a new outline takes from them.
//  What each setting does to the editor on screen is separate (see the rows marked uncovered under ST).
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Settings", .serialized)
struct SettingsBehaviors {

	@Test("ST-001 Create Rows defaults to \"indented with children\"; the other choice is \"at same level\" (what each does is ED-031 and ED-033)")
	func st001() {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		#expect(AppDefaults.shared.createRows == .indentedWithChildren)
		AppDefaults.shared.createRows = .atSameLevel
		#expect(AppDefaults.shared.createRows == .atSameLevel)
	}

	@Test("ST-002 Editor width defaults to Normal, a readable column of 700 pt scaled to the text size; Wide is 900 pt; Full Width has no limit")
	func st002() {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		#expect(AppDefaults.shared.editorMaxWidth == .normal)
		let metrics = UIFontMetrics(forTextStyle: .body)
		#expect(EditorMaxWidth.normal.points == metrics.scaledValue(for: 700))
		#expect(EditorMaxWidth.wide.points == metrics.scaledValue(for: 900))
		#expect(EditorMaxWidth.fullWidth.points == nil)

		AppDefaults.shared.editorMaxWidth = .fullWidth
		#expect(AppDefaults.shared.editorMaxWidth == .fullWidth)
	}

	@Test("ST-003 Row Indent and Row Spacing default to Medium, and each can be set to Small, Medium, or Large")
	func st003() {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		#expect(AppDefaults.shared.rowIndentSize == .medium)
		#expect(AppDefaults.shared.rowSpacingSize == .medium)
		for size in DefaultsSize.allCases {
			AppDefaults.shared.rowIndentSize = size
			AppDefaults.shared.rowSpacingSize = size
			#expect(AppDefaults.shared.rowIndentSize == size)
			#expect(AppDefaults.shared.rowSpacingSize == size)
		}
	}

	@Test("ST-006 Color palette defaults to Automatic, which follows the system; Light and Dark can be chosen")
	func st006() {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		#expect(AppDefaults.shared.userInterfaceColorPalette == .automatic)
		for palette in UserInterfaceColorPalette.allCases {
			AppDefaults.shared.userInterfaceColorPalette = palette
			#expect(AppDefaults.shared.userInterfaceColorPalette == palette)
		}
	}

	@Test("ST-007 The Shortcuts menu is hidden by default, and the setting can be turned on and off")
	func st007() {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		#expect(AppDefaults.shared.showShortcutsMenu == false)
		AppDefaults.shared.showShortcutsMenu = true
		#expect(AppDefaults.shared.showShortcutsMenu == true)
		AppDefaults.shared.showShortcutsMenu = false
		#expect(AppDefaults.shared.showShortcutsMenu == false)
	}

	@Test("ST-008 \"Use main window as default\" is off by default and animations are on by default")
	func st008() {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		#expect(AppDefaults.shared.enableMainWindowAsDefault == false)
		#expect(AppDefaults.shared.disableEditorAnimations == false)
	}

	@Test("ST-009 A new outline takes the outline defaults (numbering none, automatic links on, link-title replacement off, spell checking and auto-correct on); changing a default does not change existing outlines")
	func st009() async throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }
		let account = try #require(appDelegate.accountManager.localAccount)

		#expect(AppDefaults.shared.numberingStyle == .none)
		#expect(AppDefaults.shared.automaticallyCreateLinks == true)
		#expect(AppDefaults.shared.automaticallyChangeLinkTitles == false)
		#expect(AppDefaults.shared.checkSpellingWhileTyping == true)
		#expect(AppDefaults.shared.correctSpellingAutomatically == true)

		let first = account.createOutline(title: "ST-009 first")
		defer { account.deleteDocument(first) }
		let firstOutline = try #require(first.outline)
		firstOutline.update(defaults: AppDefaults.shared.outlineDefaults)
		#expect(firstOutline.numberingStyle == Outline.NumberingStyle.none)
		#expect(firstOutline.automaticallyCreateLinks == true)
		#expect(firstOutline.automaticallyChangeLinkTitles == false)
		#expect(firstOutline.checkSpellingWhileTyping == true)
		#expect(firstOutline.correctSpellingAutomatically == true)

		// Change every default.
		AppDefaults.shared.numberingStyle = .legal
		AppDefaults.shared.automaticallyCreateLinks = false
		AppDefaults.shared.automaticallyChangeLinkTitles = true
		AppDefaults.shared.checkSpellingWhileTyping = false
		AppDefaults.shared.correctSpellingAutomatically = false

		// The outline that exists keeps what it had.
		#expect(firstOutline.numberingStyle == Outline.NumberingStyle.none)
		#expect(firstOutline.automaticallyCreateLinks == true)
		#expect(firstOutline.automaticallyChangeLinkTitles == false)
		#expect(firstOutline.checkSpellingWhileTyping == true)
		#expect(firstOutline.correctSpellingAutomatically == true)

		// A new outline takes the new ones.
		let second = account.createOutline(title: "ST-009 second")
		defer { account.deleteDocument(second) }
		let secondOutline = try #require(second.outline)
		secondOutline.update(defaults: AppDefaults.shared.outlineDefaults)
		#expect(secondOutline.numberingStyle == .legal)
		#expect(secondOutline.automaticallyCreateLinks == false)
		#expect(secondOutline.automaticallyChangeLinkTitles == true)
		#expect(secondOutline.checkSpellingWhileTyping == false)
		#expect(secondOutline.correctSpellingAutomatically == false)
	}

	@Test("ST-011 Owner name, email, and URL default to empty; a new outline copies them, and the OPML export includes the ones that are set")
	func st011() async throws {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }
		let account = try #require(appDelegate.accountManager.localAccount)

		#expect(AppDefaults.shared.ownerName == nil)
		#expect(AppDefaults.shared.ownerEmail == nil)
		#expect(AppDefaults.shared.ownerURL == nil)

		let empty = account.createOutline(title: "ST-011 empty")
		defer { account.deleteDocument(empty) }
		let emptyOutline = try #require(empty.outline)
		emptyOutline.update(defaults: AppDefaults.shared.outlineDefaults)
		#expect(emptyOutline.ownerName == nil)
		#expect(emptyOutline.ownerEmail == nil)
		#expect(emptyOutline.ownerURL == nil)

		AppDefaults.shared.ownerName = "Pat Example"
		AppDefaults.shared.ownerEmail = "pat@example.com"
		AppDefaults.shared.ownerURL = "https://example.com/pat"

		let owned = account.createOutline(title: "ST-011 owned")
		defer { account.deleteDocument(owned) }
		let ownedOutline = try #require(owned.outline)
		ownedOutline.update(defaults: AppDefaults.shared.outlineDefaults)
		#expect(ownedOutline.ownerName == "Pat Example")
		#expect(ownedOutline.ownerEmail == "pat@example.com")
		#expect(ownedOutline.ownerURL == "https://example.com/pat")

		let opml = ownedOutline.opml()
		#expect(opml.contains("<ownerName>Pat Example</ownerName>"))
		#expect(opml.contains("<ownerEmail>pat@example.com</ownerEmail>"))
		#expect(opml.contains("<ownerID>https://example.com/pat</ownerID>"))
		// Control: the outline made before the owner was set has none of it.
		#expect(!emptyOutline.opml().contains("Pat Example"))
	}

	@Test("ST-016 \"Confirm delete completed rows\" is on by default")
	func st016() {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		#expect(AppDefaults.shared.confirmDeleteCompletedRows == true)
		AppDefaults.shared.confirmDeleteCompletedRows = false
		#expect(AppDefaults.shared.confirmDeleteCompletedRows == false)
	}

}
