//
//  SettingsWindowBehaviors.swift
//  ZavalaTests
//
//  ST-019, ST-020: settings that change the app's windows and menu bar.
//  ST-019 watches the test host's real window (the scene the app connected at launch); ST-020 asks the app
//  delegate to build the menu bar into a recording `UIMenuBuilder`, since UIKit gives a test no way to read
//  the menu it built.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

/// Records what the app delegate adds to the menu bar. Everything the delegate asks of the system menu
/// (replace, remove, look up) is accepted and ignored.
@MainActor
final class RecordingMenuBuilder: NSObject, UIMenuBuilder {

	let system: UIMenuSystem = .main
	private(set) var insertedSiblings = [UIMenu]()

	func menu(for identifier: UIMenu.Identifier) -> UIMenu? { nil }
	func action(for identifier: UIAction.Identifier) -> UIAction? { nil }
	func __command(forAction action: Selector, propertyList: Any?) -> UICommand? { nil }
	func replace(menu replacedIdentifier: UIMenu.Identifier, with replacementMenu: UIMenu) {}
	func replace(menu replacedIdentifier: UIMenu.Identifier, with replacementElements: [UIMenuElement]) {}
	func replace(action replacedIdentifier: UIAction.Identifier, with replacementElements: [UIMenuElement]) {}
	func __replaceCommand(forAction action: Selector, propertyList: Any?, with replacementElements: [UIMenuElement]) {}
	func __insert(_ elements: [UIMenuElement], beforeCommandForAction action: Selector, propertyList: Any?) {}
	func __insert(_ elements: [UIMenuElement], afterCommandForAction action: Selector, propertyList: Any?) {}
	func __removeCommand(forAction action: Selector, propertyList: Any?) {}
	func insertElements(_ elements: [UIMenuElement], beforeMenu identifier: UIMenu.Identifier) {}
	func insertElements(_ elements: [UIMenuElement], afterMenu identifier: UIMenu.Identifier) {}
	func insertElements(_ elements: [UIMenuElement], atStartOfMenu identifier: UIMenu.Identifier) {}
	func insertElements(_ elements: [UIMenuElement], atEndOfMenu identifier: UIMenu.Identifier) {}
	func insertElements(_ elements: [UIMenuElement], beforeAction identifier: UIAction.Identifier) {}
	func insertElements(_ elements: [UIMenuElement], afterAction identifier: UIAction.Identifier) {}
	func remove(action removedIdentifier: UIAction.Identifier) {}
	func replaceChildren(ofMenu parentIdentifier: UIMenu.Identifier, from childrenBlock: ([UIMenuElement]) -> [UIMenuElement]) {}
	func remove(menu removedIdentifier: UIMenu.Identifier) {}
	func insertSibling(_ siblingMenu: UIMenu, beforeMenu siblingIdentifier: UIMenu.Identifier) { insertedSiblings.append(siblingMenu) }
	func insertSibling(_ siblingMenu: UIMenu, afterMenu siblingIdentifier: UIMenu.Identifier) { insertedSiblings.append(siblingMenu) }
	func insertChild(_ childMenu: UIMenu, atStartOfMenu parentIdentifier: UIMenu.Identifier) {}
	func insertChild(_ childMenu: UIMenu, atEndOfMenu parentIdentifier: UIMenu.Identifier) {}
}

@MainActor
@Suite("Settings: windows and menus", .serialized)
struct SettingsWindowBehaviors {

	@Test("ST-019 Light and Dark force the appearance of the window as soon as the setting changes, and Automatic gives it back to the system")
	func st019() async throws {
		SettingsFixture.freshInstall()
		let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
		let window = try #require(scene.windows.first, "the test host's main window")
		defer {
			AppDefaults.shared.userInterfaceColorPalette = .automatic
			SettingsFixture.freshInstall()
		}

		func waitForStyle(_ style: UIUserInterfaceStyle, _ palette: UserInterfaceColorPalette) async throws {
			AppDefaults.shared.userInterfaceColorPalette = palette
			for _ in 0..<100 where window.overrideUserInterfaceStyle != style {
				try await Task.sleep(for: .milliseconds(20))
			}
			#expect(window.overrideUserInterfaceStyle == style, "\(palette) should set the window to \(style.rawValue)")
		}

		try await waitForStyle(.unspecified, .automatic)
		try await waitForStyle(.dark, .dark)
		try await waitForStyle(.light, .light)
		try await waitForStyle(.dark, .dark)
		try await waitForStyle(.unspecified, .automatic)
	}

	@Test("ST-020 Show Shortcuts Menu adds a Shortcuts menu, listing the shortcuts chosen in Settings, to the menu bar, and turning it off takes it away")
	func st020() {
		SettingsFixture.freshInstall()
		defer { SettingsFixture.freshInstall() }

		func shortcutsMenu() -> UIMenu? {
			let builder = RecordingMenuBuilder()
			appDelegate.buildMenu(with: builder)
			return builder.insertedSiblings.first { $0.title == .shortcutsControlLabel }
		}

		#expect(!AppDefaults.shared.showShortcutsMenu, "the menu is off on a fresh install")
		#expect(shortcutsMenu() == nil, "so the menu bar has no Shortcuts menu")

		AppDefaults.shared.shortcutsMenuEntries = ["Make a list", "Archive outline"]
		AppDefaults.shared.showShortcutsMenu = true
		let menu = shortcutsMenu()
		#expect(menu != nil, "turning it on adds the Shortcuts menu")
		let list = menu?.children.compactMap { $0 as? UIMenu }.first
		#expect(list?.children.map(\.title) == ["Make a list", "Archive outline"], "it lists the shortcuts chosen in Settings, in order")

		AppDefaults.shared.shortcutsMenuEntries = ["Only one"]
		let changed = shortcutsMenu()?.children.compactMap { $0 as? UIMenu }.first
		#expect(changed?.children.map(\.title) == ["Only one"], "and follows a change to that list")

		AppDefaults.shared.showShortcutsMenu = false
		#expect(shortcutsMenu() == nil, "turning it off takes the menu away again")
	}
}
