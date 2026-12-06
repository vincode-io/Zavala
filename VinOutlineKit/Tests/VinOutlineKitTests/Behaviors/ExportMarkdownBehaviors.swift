//
//  ExportMarkdownBehaviors.swift
//  VinOutlineKitTests
//
//  EX-001..004: what the Markdown List and Markdown Doc exports look like.
//  The tests compare the whole exported text. They never look at the saved file.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit

@Suite("Markdown export")
final class ExportMarkdownBehaviors: VOKTestCase {

	@Test("EX-001 Markdown List starts with the title, then each row as a list item, nested with tabs, notes indented under the item")
	func ex001() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			  > A note on Alpha
			  - Alpha child
			    - Alpha grandchild
			- Bravo
			""")
		defer { deleteAccountManager(accountManager) }

		#expect(outline.markdownList(format: false) == """
			# Behavior Fixture

			* Alpha

			  A note on Alpha


				* Alpha child
					* Alpha grandchild
			* Bravo

			""")
	}

	@Test("NM-004 With numbering on, Markdown List numbers each item among its siblings, at every level")
	func nm004() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			  - Alpha child
			    - Alpha grandchild
			  - Second child
			- Bravo
			""")
		defer { deleteAccountManager(accountManager) }

		outline.numberingStyle = .simple
		#expect(outline.markdownList(format: false) == """
			# Behavior Fixture

			1. Alpha
				1. Alpha child
					1. Alpha grandchild
				2. Second child
			2. Bravo

			""")
	}

	@Test("EX-002 Completed rows are exported struck through")
	func ex002() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- [x] Done
			  - [x] Done child
			  - Open child
			- Open
			""")
		defer { deleteAccountManager(accountManager) }

		#expect(outline.markdownList(format: false) == """
			# Behavior Fixture

			* ~~Done~~
				* ~~Done child~~
				* Open child
			* Open

			""")
	}

	@Test("EX-003 Markdown Doc turns rows with a note into headings, deeper ones into deeper headings, and rows without a note into list items")
	func ex003() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Chapter
			  > Chapter text
			  - Section
			    > Section text
			    - Point one
			    - Point two
			- Loose item
			""")
		defer { deleteAccountManager(accountManager) }

		#expect(outline.markdownDoc() == """
			# Behavior Fixture

			## Chapter

			Chapter text

			### Section

			Section text

			* Point one
			* Point two
			* Loose item
			""")
	}
}
