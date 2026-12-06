//
//  HistoryBehaviors.swift
//  ZavalaTests
//
//  HS-001..005, 007: the Back and Forward stacks and the recently opened list.
//  Each test builds its own main window (`MainWindowHarness`, the three-column split view set up as the scene
//  delegate does) so it starts with empty stacks, and opens documents by selecting them in the documents list,
//  as a click does.
//  Back and Forward are checked through the menu commands' availability and the document the editor shows.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala


@MainActor
@Suite("History", .serialized)
struct HistoryBehaviors {

	@Test("HS-001 Back and Forward are unavailable when their stacks are empty")
	func hs001() async throws {
		let h = try await MainWindowHarness.open(["HS1 A", "HS1 B"])
		#expect(!h.canGoBack)
		#expect(!h.canGoForward)

		try await h.open("HS1 A")
		#expect(!h.canGoBack, "Nothing was opened before the first document.")
		#expect(!h.canGoForward)

		try await h.open("HS1 B")
		#expect(h.canGoBack)
		#expect(!h.canGoForward)

		try await h.goBack(to: "HS1 A")
		#expect(!h.canGoBack, "Back used up its stack.")
		#expect(h.canGoForward)

		try await h.goForward(to: "HS1 B")
		#expect(h.canGoBack)
		#expect(!h.canGoForward, "Forward used up its stack.")
		await h.close()
	}

	@Test("HS-002 Opening another document puts the previous one on the Back stack; Back returns to it and Forward goes to the one you left")
	func hs002() async throws {
		let h = try await MainWindowHarness.open(["HS2 A", "HS2 B", "HS2 C"])
		try await h.open("HS2 A")
		try await h.open("HS2 B")
		try await h.open("HS2 C")
		#expect(h.backTitles == ["HS2 B", "HS2 A"])

		try await h.goBack(to: "HS2 B")
		#expect(h.backTitles == ["HS2 A"])
		#expect(h.forwardTitles == ["HS2 C"])

		try await h.goBack(to: "HS2 A")
		#expect(h.backTitles == [])
		#expect(h.forwardTitles == ["HS2 B", "HS2 C"])

		try await h.goForward(to: "HS2 B")
		#expect(h.backTitles == ["HS2 A"])
		#expect(h.forwardTitles == ["HS2 C"])
		await h.close()
	}

	@Test("HS-003 Opening a new document after going Back clears the Forward stack")
	func hs003() async throws {
		let h = try await MainWindowHarness.open(["HS3 A", "HS3 B", "HS3 C", "HS3 D"])
		try await h.open("HS3 A")
		try await h.open("HS3 B")
		try await h.open("HS3 C")
		try await h.goBack(to: "HS3 B")
		#expect(h.canGoForward)

		try await h.open("HS3 D")
		#expect(!h.canGoForward)
		#expect(h.forwardTitles == [])
		#expect(h.backTitles == ["HS3 B", "HS3 A"])
		await h.close()
	}

	@Test("HS-004 The Back stack keeps the 10 most recent entries")
	func hs004() async throws {
		let titles = (0..<13).map { "HS4 \(String(format: "%02d", $0))" }
		let h = try await MainWindowHarness.open(titles)
		for title in titles {
			try await h.open(title)
		}
		#expect(h.backTitles.count == 10)
		#expect(h.backTitles.first == "HS4 11")
		#expect(h.backTitles.last == "HS4 02", "The two oldest, 00 and 01, were dropped.")

		// The oldest entry on the Back menu is the tenth: choosing it goes straight there.
		h.split.goBackward(try #require(h.split.editorViewController), to: 9)
		try await h.waitUntil("the oldest Back entry is shown") { h.shownTitle == "HS4 02" }
		await h.settle()
		#expect(!h.canGoBack)
		#expect(h.forwardTitles.count == 10, "Everything it skipped is on the Forward stack.")
		await h.close()
	}

	@Test("HS-005 Clicking the same document twice in a row doesn't add it twice to the Back stack")
	func hs005() async throws {
		let h = try await MainWindowHarness.open(["HS5 A", "HS5 B"])
		try await h.open("HS5 A")
		try await h.open("HS5 B")
		try await h.open("HS5 B")
		await h.settle()
		#expect(h.backTitles == ["HS5 A"])

		try await h.goBack(to: "HS5 A")
		#expect(!h.canGoBack)
		await h.close()
	}

	@Test("HS-006 The Back and Forward stacks are saved with the window and restored in the window that replaces it, leaving out documents that no longer exist")
	func hs006() async throws {
		let h = try await MainWindowHarness.open(["HS6 A", "HS6 B", "HS6 C"])
		try await h.open("HS6 A")
		try await h.open("HS6 B")
		try await h.open("HS6 C")
		try await h.goBack(to: "HS6 B")
		#expect(h.backTitles == ["HS6 A"])
		#expect(h.forwardTitles == ["HS6 C"])

		// The system archives the activity between runs, so the saved values must survive a property list.
		let saved = try #require(h.split.stateRestorationActivity.userInfo)
		let data = try PropertyListSerialization.data(fromPropertyList: saved, format: .binary, options: 0)
		let restoredInfo = try #require(try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [AnyHashable: Any])

		let restored = try await MainWindowHarness.open([], sharing: h)
		#expect(!restored.canGoBack && !restored.canGoForward, "A new window starts with empty stacks.")
		await restored.split.handle(restoredInfo, isNavigationBranch: true)
		try await restored.waitUntil("the restored window shows \"HS6 B\"") { restored.shownTitle == "HS6 B" }
		#expect(restored.backTitles == ["HS6 A"])
		#expect(restored.forwardTitles == ["HS6 C"])
		#expect(restored.canGoBack && restored.canGoForward)

		try await restored.goForward(to: "HS6 C")
		try await restored.goBack(to: "HS6 B")
		try await restored.goBack(to: "HS6 A")
		await restored.close()

		// A document deleted before the restore drops out of the stacks.
		h.account.deleteDocument(try h.document("HS6 C"))
		let later = try await MainWindowHarness.open([], sharing: h)
		await later.split.handle(restoredInfo, isNavigationBranch: true)
		try await later.waitUntil("the later window shows \"HS6 B\"") { later.shownTitle == "HS6 B" }
		#expect(later.backTitles == ["HS6 A"])
		#expect(later.forwardTitles == [])
		await later.close()
		await h.close()
	}

	@Test("HS-007 The recently opened list shows the last documents opened, most recent first, 4 as app shortcuts; deleted documents drop out")
	func hs007() async throws {
		let titles = (1...6).map { "HS7 \($0)" }
		let h = try await MainWindowHarness.open(titles)
		for title in titles {
			try await h.open(title)
		}
		// Re-opening an earlier one moves it to the front rather than listing it twice.
		try await h.open("HS7 3")

		func shortcuts() -> [String] {
			(UIApplication.shared.shortcutItems ?? []).reversed().map(\.localizedTitle)
		}
		#expect(shortcuts() == ["HS7 3", "HS7 6", "HS7 5", "HS7 4"])

		h.account.deleteDocument(try h.document("HS7 6"))
		try await h.waitUntil("the deleted document leaves the list") { !shortcuts().contains("HS7 6") }
		#expect(shortcuts() == ["HS7 3", "HS7 5", "HS7 4", "HS7 2"])
		await h.close()
	}
}
