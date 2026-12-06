//
//  OutputAvailabilityBehaviors.swift
//  ZavalaTests
//
//  PR-003, SH-002, EX-010: when the main window offers Print, Share, and Export.
//  The commands are asked the way the menu bar asks: `canPerformAction` on the main window.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Print, share, and export availability", .serialized)
struct OutputAvailabilityBehaviors {

	private static let printCommands: [(name: String, action: Selector)] = [
		("Print Doc", .printDocs), ("Print List", .printLists), ("Print Screen", .printScreens),
	]

	private static let exportCommands: [(name: String, action: Selector)] = [
		("Export PDF Doc", .exportPDFDocs), ("Export PDF List", .exportPDFLists),
		("Export HTML Doc", .exportHTMLDocs), ("Export HTML List", .exportHTMLLists),
		("Export Markdown Doc", .exportMarkdownDocs), ("Export Markdown List", .exportMarkdownLists),
		("Export OPML", .exportOPMLs),
	]

	private func expectOffered(_ commands: [(name: String, action: Selector)], by harness: MainWindowHarness, _ offered: Bool,
							   _ why: String, sourceLocation: SourceLocation = #_sourceLocation) {
		for command in commands {
			#expect(harness.split.canPerformAction(command.action, withSender: nil) == offered,
					"\(command.name) \(offered ? "should be" : "shouldn't be") offered \(why)", sourceLocation: sourceLocation)
		}
	}

	@Test("PR-003 Print Doc, Print List, and Print Screen are unavailable when no outline is open")
	func pr003() async throws {
		let harness = try await MainWindowHarness.open(["PR3 Outline"])

		#expect(harness.shownTitle == nil, "the window starts with no outline open")
		expectOffered(Self.printCommands, by: harness, false, "with no outline open")

		try await harness.open("PR3 Outline")
		expectOffered(Self.printCommands, by: harness, true, "with an outline open")

		await harness.close()
		expectOffered(Self.printCommands, by: harness, false, "once the outline is closed")
	}

	@Test("SH-002 Share is unavailable when no outline is open")
	func sh002() async throws {
		let harness = try await MainWindowHarness.open(["SH2 Outline"])

		#expect(harness.shownTitle == nil, "the window starts with no outline open")
		expectOffered([("Share", .share)], by: harness, false, "with no outline open")

		try await harness.open("SH2 Outline")
		expectOffered([("Share", .share)], by: harness, true, "with an outline open")

		await harness.close()
		expectOffered([("Share", .share)], by: harness, false, "once the outline is closed")
	}

	@Test("EX-010 Every Export command is unavailable for a locked outline that is showing its locked screen")
	func ex010() async throws {
		LockFixture.reset()
		defer { LockFixture.reset() }

		let harness = try await MainWindowHarness.open(["EX10 Open", "EX10 Locked"])
		let locked = try #require(harness.document("EX10 Locked").outline)
		try await LockFixture.lock(locked)

		try await harness.open("EX10 Open")
		expectOffered(Self.exportCommands, by: harness, true, "for an outline that isn't locked")

		// A locked outline opened with no lock session shows the locked screen instead of its rows.
		try await harness.open("EX10 Locked")
		await harness.settle()
		let editor = try #require(harness.split.editorViewController)
		#expect(editor.isShowingLockedView, "the locked outline should show its locked screen")
		expectOffered(Self.exportCommands, by: harness, false, "for a locked outline")

		await harness.close()
	}
}
