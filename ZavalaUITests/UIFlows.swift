//
//  UIFlows.swift
//  ZavalaUITests
//
//  L3 flows for behaviors that need the app's real windows and dialogs: Settings, Get Info, Open Quickly, the sidebar.
//  Each flow is named with the IDs of the behaviors it confirms. They run on the Mac only, with nobody using it.
//

import Foundation
import Testing
import XCTest
import UIKit

@MainActor
@Suite("UI flows with real windows and dialogs", .serialized)
struct UIFlows {

	@Test("ST-010 The Auto-correct switch is disabled while Check Spelling While Typing is off, and works again when it is on")
	func autoCorrectSwitch() async throws {
		let smoke = try SmokeApp.newOutline()
		defer { smoke.close() }
		let settings = try smoke.openSettings()
		let spelling = settings.switches["Check Spelling While Typing"]
		let autoCorrect = settings.switches["Correct Spelling Automatically"]
		try smoke.scrollSettings(settings, to: autoCorrect)
		let before = autoCorrect.isEnabled
		let spellingBefore = spelling.value as? String

		spelling.click()
		let becameDisabled = await smoke.waitUntil { !autoCorrect.isEnabled }

		spelling.click()
		let becameEnabled = await smoke.waitUntil { autoCorrect.isEnabled }

		#expect(before, "Auto-correct starts enabled (spelling check is on: \(spellingBefore ?? "?"))")
		#expect(becameDisabled, "Auto-correct is disabled while spell checking is off")
		#expect(becameEnabled, "Auto-correct is enabled again once spell checking is on")
	}

	@Test("ST-023 Restore Defaults in the Fonts settings asks for confirmation first, and Cancel leaves the fonts alone")
	func restoreDefaults() async throws {
		let smoke = try SmokeApp.newOutline()
		defer { smoke.close() }
		let settings = try smoke.openSettings()
		let fontsLink = settings.buttons["Fonts"]
		try smoke.scrollSettings(settings, to: fontsLink)
		fontsLink.click()
		let restore = settings.buttons["Restore"]
		try smoke.require(restore.waitForExistence(timeout: 5), "the Fonts page is open")

		// Change the fonts: add a numbering level, which adds a row to the list.
		let addedRow = settings.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Numbering Level 2'")).firstMatch
		#expect(!addedRow.exists)
		settings.buttons["Add"].click()
		smoke.app.menuItems["add_numbering_level"].click()
		let save = smoke.app.buttons["Save"].firstMatch
		try smoke.require(save.waitForExistence(timeout: 5), "the font sheet for the new level opens")
		save.click()
		try smoke.require(addedRow.waitForExistence(timeout: 5), "the fonts list has a Numbering Level 2 row")

		// Restore asks first: the alert is up, and nothing has changed yet.
		restore.click()
		let alert = smoke.app.sheets.firstMatch
		try smoke.require(alert.waitForExistence(timeout: 5), "Restore asks for confirmation")
		#expect(alert.staticTexts.matching(NSPredicate(format: "value == 'Restore Defaults'")).count == 1, "The alert is the Restore Defaults question")
		#expect(addedRow.exists, "Nothing is restored before the question is answered")

		// Cancel leaves the fonts alone.
		alert.buttons.matching(NSPredicate(format: "title == 'Cancel'")).firstMatch.click()
		let closed = await smoke.waitUntil { !alert.exists }
		#expect(closed, "Cancel closes the alert")
		#expect(addedRow.exists, "Cancel leaves the fonts alone")

		// Confirming does restore them, so the alert above was in the way of something.
		restore.click()
		try smoke.require(alert.waitForExistence(timeout: 5), "Restore asks again")
		alert.buttons.matching(NSPredicate(format: "title == 'Restore'")).firstMatch.click()
		let restored = await smoke.waitUntil { !addedRow.exists }
		#expect(restored, "Restore puts the default fonts back, which removes the added level")
	}

	/// Opens Get Info (Ctrl-Cmd-I) for the open outline and returns its sheet.
	private func openGetInfo(_ smoke: SmokeApp, sourceLocation: SourceLocation = #_sourceLocation) throws -> XCUIElement {
		smoke.key("i", [.control, .command])
		let sheet = smoke.app.sheets.firstMatch
		try smoke.require(sheet.waitForExistence(timeout: 5), "Get Info opens", sourceLocation: sourceLocation)
		return sheet
	}

	@Test("LK-008 Get Info shows the outline's own settings, and changing them applies to that outline only")
	func getInfo() async throws {
		let smoke = try SmokeApp.newOutline(title: "Alpha plan")
		defer { smoke.close() }
		smoke.type("A row")
		smoke.key(.escape)

		// The numbering style popup is the first button after Cancel and Done.
		func numberingStyle(_ sheet: XCUIElement) -> String { sheet.buttons.element(boundBy: 2).label }

		// A new outline starts with the defaults. Change three settings on this one.
		var sheet = try openGetInfo(smoke)
		#expect(numberingStyle(sheet) == "None")
		#expect(sheet.switches["Create Links Automatically"].value as? String == "1")
		sheet.buttons.element(boundBy: 2).click()
		smoke.app.menuItems["Simple"].click()
		sheet.switches["Create Links Automatically"].click()
		sheet.textFields["Name"].click()
		smoke.type("Pat")
		sheet.buttons["Done"].click()
		let closed = await smoke.waitUntil { !smoke.app.sheets.firstMatch.exists }
		try smoke.require(closed, "Done closes Get Info")
		#expect(smoke.app.staticTexts["1."].waitForExistence(timeout: 5), "The outline now shows its rows numbered")

		// Another outline has its own settings: still the defaults.
		try smoke.addOutline(title: "Bravo plan")
		sheet = try openGetInfo(smoke)
		#expect(numberingStyle(sheet) == "None", "The other outline's numbering style is unchanged")
		#expect(sheet.switches["Create Links Automatically"].value as? String == "1", "The other outline's link setting is unchanged")
		#expect((sheet.textFields["Name"].value as? String ?? "") == "", "The other outline has no owner name")
		smoke.key(.escape)
		_ = await smoke.waitUntil { !smoke.app.sheets.firstMatch.exists }

		// Back in the first outline, Get Info shows what was set.
		smoke.sidebarCell("Alpha plan").click()
		let alphaTitle = smoke.app.textViews.matching(NSPredicate(format: "value == 'Alpha plan'")).firstMatch
		try smoke.require(alphaTitle.waitForExistence(timeout: 5), "the first outline is open again")
		smoke.key(.escape)
		sheet = try openGetInfo(smoke)
		#expect(numberingStyle(sheet) == "Simple")
		#expect(sheet.switches["Create Links Automatically"].value as? String == "0")
		#expect(sheet.textFields["Name"].value as? String == "Pat")
		smoke.key(.escape)
	}

	/// The title of the outline that's open in the editor.
	private func openTitle(_ smoke: SmokeApp) -> String {
		smoke.app.textViews.firstMatch.value as? String ?? ""
	}

	/// Opens Open Quickly (Shift-Cmd-O) and returns its search field.
	private func openQuickly(_ smoke: SmokeApp, sourceLocation: SourceLocation = #_sourceLocation) throws -> XCUIElement {
		smoke.key("o", [.shift, .command])
		let field = smoke.app.textFields["Open Quickly"]
		try smoke.require(field.waitForExistence(timeout: 5), "Open Quickly opens", sourceLocation: sourceLocation)
		return field
	}

	/// Two outlines, with the second one open.
	private func twoOutlines() throws -> SmokeApp {
		let smoke = try SmokeApp.newOutline(title: "Alpha plan")
		try smoke.addOutline(title: "Bravo plan")
		smoke.key(.escape)
		try smoke.require(openTitle(smoke) == "Bravo plan", "the second outline is open")
		return smoke
	}

	private func dialogIsOpen(_ smoke: SmokeApp) -> Bool { smoke.app.sheets.firstMatch.exists }

	@Test("OQ-001 Open Quickly goes to the outline that the typed text matches; text that matches nothing opens nothing and the dialog stays")
	func openQuicklyFilters() async throws {
		let smoke = try twoOutlines()
		defer { smoke.close() }

		_ = try openQuickly(smoke)
		smoke.type("Al")
		smoke.key(.return)
		let toAlpha = await smoke.waitUntil { openTitle(smoke) == "Alpha plan" }
		#expect(toAlpha, "\"Al\" goes to Alpha plan (the open outline is \(openTitle(smoke)))")

		_ = try openQuickly(smoke)
		smoke.type("Br")
		smoke.key(.return)
		let toBravo = await smoke.waitUntil { openTitle(smoke) == "Bravo plan" }
		#expect(toBravo, "\"Br\" goes to Bravo plan (the open outline is \(openTitle(smoke)))")

		_ = try openQuickly(smoke)
		smoke.type("Zzz")
		smoke.key(.return)
		try await Task.sleep(for: .seconds(1))
		#expect(openTitle(smoke) == "Bravo plan", "Text that matches nothing opens nothing")
		#expect(dialogIsOpen(smoke), "The dialog stays open")
		smoke.key(.escape)
	}

	@Test("OQ-002 Return opens the matching outline and closes Open Quickly; Escape closes it with no change")
	func openQuicklyClose() async throws {
		let smoke = try twoOutlines()
		defer { smoke.close() }

		_ = try openQuickly(smoke)
		smoke.type("Al")
		smoke.key(.return)
		let closedAfterReturn = await smoke.waitUntil { !dialogIsOpen(smoke) }
		#expect(closedAfterReturn, "Return closes the dialog")
		#expect(openTitle(smoke) == "Alpha plan", "Return opens the match")

		_ = try openQuickly(smoke)
		smoke.type("Br")
		smoke.key(.escape)
		let closedAfterEscape = await smoke.waitUntil { !dialogIsOpen(smoke) }
		#expect(closedAfterEscape, "Escape closes the dialog")
		#expect(openTitle(smoke) == "Alpha plan", "Escape leaves the open outline as it was")
	}

	/// Types a tag into the open outline's tags field.
	private func addTag(_ name: String, _ smoke: SmokeApp, sourceLocation: SourceLocation = #_sourceLocation) throws {
		let field = smoke.app.textFields.matching(NSPredicate(format: "placeholderValue == 'Tag'")).firstMatch
		try smoke.require(field.waitForExistence(timeout: 5), "the tags field is there", sourceLocation: sourceLocation)
		field.click()
		smoke.type("\(name)\n")
	}

	/// The value (document count) shown on a sidebar cell.
	private func count(_ smoke: SmokeApp, _ label: String) -> String {
		smoke.sidebarCell(label).value as? String ?? "-"
	}

	@Test("TG-011 The sidebar shows tags in a tree with the number of documents under each, updating as documents are tagged")
	func sidebarTags() async throws {
		let smoke = try SmokeApp.newOutline(title: "Alpha plan")
		defer { smoke.close() }
		try addTag("work/plans", smoke)
		let one = await smoke.waitUntil { count(smoke, "work") == "1" }
		#expect(one, "work counts the outline tagged work/plans (shows \(count(smoke, "work")))")

		try smoke.addOutline(title: "Bravo plan")
		try addTag("work/ideas", smoke)
		let two = await smoke.waitUntil { count(smoke, "work") == "2" }
		#expect(two, "work counts both outlines (shows \(count(smoke, "work")))")

		// Clicking the left end of the row opens it: the sub-tags are listed under it, one level in.
		smoke.sidebarCell("work").coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.5)).click()
		let opened = await smoke.waitUntil { smoke.sidebarCell("plans").exists && smoke.sidebarCell("ideas").exists }
		try smoke.require(opened, "the work tag opens to show its sub-tags")
		#expect(count(smoke, "plans") == "1")
		#expect(count(smoke, "ideas") == "1")
		#expect(smoke.sidebarCell("plans").frame.minY > smoke.sidebarCell("work").frame.minY, "The sub-tags are listed under their parent")

		// Tagging another outline updates the counts at once.
		smoke.sidebarCell("Alpha plan").click()
		try addTag("work/ideas", smoke)
		let ideasTwo = await smoke.waitUntil { count(smoke, "ideas") == "2" }
		#expect(ideasTwo, "ideas now counts both outlines (shows \(count(smoke, "ideas")))")
		#expect(count(smoke, "work") == "2", "work still counts each outline once")
	}

	@Test("TG-014 Delete Tag in the sidebar asks for confirmation first, and Cancel leaves the tag alone")
	func deleteTagAsks() async throws {
		let smoke = try SmokeApp.newOutline(title: "Alpha plan")
		defer { smoke.close() }
		try addTag("work", smoke)
		let tagCell = smoke.sidebarCell("work")
		try smoke.require(tagCell.waitForExistence(timeout: 5), "the sidebar lists the work tag")
		let pill = smoke.app.staticTexts["work"]

		tagCell.rightClick()
		smoke.app.menuItems["delete"].click()
		let alert = smoke.app.sheets.firstMatch
		try smoke.require(alert.waitForExistence(timeout: 5), "Delete asks for confirmation")
		#expect(tagCell.exists, "The tag is still there while the question is open")

		alert.buttons.matching(NSPredicate(format: "title == 'Cancel'")).firstMatch.click()
		let closed = await smoke.waitUntil { !alert.exists }
		#expect(closed, "Cancel closes the question")
		#expect(tagCell.exists, "Cancel leaves the tag in the sidebar")
		#expect(pill.exists, "Cancel leaves the tag on the outline")

		// Confirming does delete it, so the question above was in the way of something.
		tagCell.rightClick()
		smoke.app.menuItems["delete"].click()
		try smoke.require(alert.waitForExistence(timeout: 5), "Delete asks again")
		alert.buttons.matching(NSPredicate(format: "title == 'Delete'")).firstMatch.click()
		let gone = await smoke.waitUntil { !tagCell.exists }
		#expect(gone, "Delete removes the tag from the sidebar")
		#expect(await smoke.waitUntil { !pill.exists }, "Delete removes the tag from the outline")
	}

	@Test("IM-006 Clicking an image opens it in its own viewer window with a share button; closing the window returns to the outline as it was")
	func imageViewer() async throws {
		let smoke = try SmokeApp.newOutline(title: "Alpha plan")
		defer { smoke.close() }

		// A picture on the clipboard, pasted into the first row. (Insert Image asks for a file in a system dialog.)
		let picture = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 80)).image { context in
			UIColor.systemOrange.setFill()
			context.fill(CGRect(x: 0, y: 0, width: 120, height: 80))
		}
		UIPasteboard.general.image = picture
		defer { UIPasteboard.general.items = [] }
		smoke.key("v", .command)
		let row = smoke.app.textViews.element(boundBy: 1)
		let pasted = await smoke.waitUntil { (row.value as? String ?? "").contains("\u{FFFC}") }
		try smoke.require(pasted, "the row holds the pasted image")
		smoke.key(.escape)
		let windowsBefore = smoke.app.windows.count
		#expect(!smoke.app.buttons["Share"].exists, "No share button before the image is opened")

		row.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 30, dy: 30)).click()
		let opened = await smoke.waitUntil { smoke.app.windows.count > windowsBefore }
		try smoke.require(opened, "the image opens in a new window")
		#expect(smoke.app.buttons["Share"].waitForExistence(timeout: 5), "The viewer has a share button")

		// Close the viewer with its own close button; it is the window that isn't the outline's.
		let viewer = smoke.app.windows.allElementsBoundByIndex.first { $0.frame.width < 400 && $0.frame.width > 0 }
		try smoke.require(viewer != nil, "the viewer window can be found")
		viewer?.buttons["_XCUI:CloseWindow"].click()
		let closed = await smoke.waitUntil { smoke.app.windows.count == windowsBefore }
		#expect(closed, "Closing the viewer closes only the viewer")
		#expect(!smoke.app.buttons["Share"].exists, "The share button went with it")
		#expect(openTitle(smoke) == "Alpha plan", "The outline is still open")
		#expect((row.value as? String ?? "").contains("\u{FFFC}"), "The image is still in the row")
	}

	private func rows(_ smoke: SmokeApp) -> [String] {
		smoke.app.textViews.allElementsBoundByIndex.map { $0.value as? String ?? "" }
	}

	/// Opens Find & Replace with three rows that each contain "apple", finds "apple", and types "kiwi" as the replacement.
	private func startReplacing(_ smoke: SmokeApp) async throws {
		smoke.type("apple one\napple two\napple three")
		smoke.key(.escape)
		smoke.app.menuBars.menuItems["find_&_replace"].click()
		try smoke.require(smoke.app.textFields["find.searchField"].waitForExistence(timeout: 5), "the find bar opens")
		smoke.type("apple")
		smoke.app.textFields["find.replaceField"].click()
		smoke.type("kiwi")
		// The find bar filters the outline to the rows that match.
		let found = await smoke.waitUntil { rows(smoke).count == 3 && rows(smoke).allSatisfy { $0.lowercased().contains("apple") } }
		try smoke.require(found, "the three matching rows are shown (shown: \(rows(smoke)))")
	}

	private func replacedCount(_ smoke: SmokeApp) -> Int {
		rows(smoke).filter { $0.contains("kiwi") }.count
	}

	@Test("SR-016 In the find bar, each press of Replace changes one match and moves on to the next, until every match is replaced")
	func replaceOneByOne() async throws {
		let smoke = try SmokeApp.newOutline(title: "Alpha plan")
		defer { smoke.close() }
		try await startReplacing(smoke)
		let replace = smoke.app.buttons["Replace"].firstMatch

		for expected in 1...3 {
			replace.click()
			let changed = await smoke.waitUntil { replacedCount(smoke) == expected }
			#expect(changed, "After \(expected) press(es) of Replace, \(expected) row(s) are replaced (rows: \(rows(smoke)))")
		}
		#expect(rows(smoke).allSatisfy { $0.hasPrefix("kiwi") }, "Every match is replaced: \(rows(smoke))")

		// Nothing is left to replace, and pressing it again is harmless.
		replace.click()
		try await Task.sleep(for: .seconds(1))
		#expect(replacedCount(smoke) == 3)
		#expect(smoke.app.state == .runningForeground, "The app is still running")
	}

	@Test("SR-017 In the find bar, All replaces every match at once")
	func replaceAllInFindBar() async throws {
		let smoke = try SmokeApp.newOutline(title: "Alpha plan")
		defer { smoke.close() }
		try await startReplacing(smoke)

		smoke.app.buttons["All"].firstMatch.click()
		let all = await smoke.waitUntil { replacedCount(smoke) == 3 }
		#expect(all, "All replaces the three matches (rows: \(rows(smoke)))")
		#expect(rows(smoke).sorted() == ["kiwi one", "kiwi three", "kiwi two"], "Each row keeps the rest of its text")
	}
}
