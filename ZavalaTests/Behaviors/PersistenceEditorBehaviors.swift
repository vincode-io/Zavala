//
//  PersistenceEditorBehaviors.swift
//  ZavalaTests
//
//  PS-025: text typed into a row, with no pause and no other edit, is kept when the user leaves the outline.
//  The rest of the PS behaviors are model-level (VinOutlineKitTests). Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
@Suite("Persistence in the editor", .serialized)
struct PersistenceEditorBehaviors {

	@Test("PS-025 Text typed into a row and not yet turned into an edit is kept when the user leaves the outline right after typing")
	func ps025() async throws {
		let editor = try await EditorHarness.open("""
			- Alpha
			- Bravo
			""")
		try await editor.placeCursor(in: "Alpha", at: 5)
		try await editor.type("!")

		// Control: the typing is only in the text view; the outline has not been told yet.
		#expect(editor.outline.rows.first?.topic?.string == "Alpha")

		// Leaving the outline: the editor ends editing, which hands the typing to the outline. Then the outline is closed.
		// This is what open(nil) does first, without its background unload, so the test can close the outline itself.
		await editor.leaveOutline()
		for _ in 0..<5 where !editor.outline.rows.isEmpty {
			await editor.outline.unload()
		}
		#expect(editor.outline.rows.isEmpty, "Control: the outline's rows were dropped from memory, so what comes back was read from disk.")

		editor.outline.load()
		expectOutline(editor.outline, """
			- Alpha!
			- Bravo
			""")
		await editor.close()
	}

}
