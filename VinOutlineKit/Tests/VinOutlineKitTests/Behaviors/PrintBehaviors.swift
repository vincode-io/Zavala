//
//  PrintBehaviors.swift
//  VinOutlineKitTests
//
//  PR-001, PR-002: what Print Doc and Print List put on the page.
//  The tests read the attributed string the app hands to the print panel: each line's text, its font size and
//  how far it is indented. They never look at a PDF or at the print panel.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit

@Suite("Print")
final class PrintBehaviors: VOKTestCase {

	/// One printed paragraph: its text, the size of its font, and where its first line starts.
	private struct Line: Equatable, CustomStringConvertible {
		let text: String
		let size: CGFloat
		let indent: CGFloat
		var description: String { "\(text) [\(size)pt, indent \(indent)]" }
	}

	/// The non-blank paragraphs of what would be printed, in order.
	private func lines(_ printed: NSAttributedString) -> [Line] {
		var result = [Line]()
		let whole = printed.string as NSString
		whole.enumerateSubstrings(in: NSRange(location: 0, length: whole.length), options: .byParagraphs) { text, range, _, _ in
			guard let text, !text.isEmpty else { return }
			// The font of the row's own text, at the end of the line: the bullet or number in front has none.
			let font = printed.attribute(.font, at: range.location + range.length - 1, effectiveRange: nil) as? UIFont
			let style = printed.attribute(.paragraphStyle, at: range.location, effectiveRange: nil) as? NSParagraphStyle
			result.append(Line(text: text, size: font?.pointSize ?? 0, indent: style?.firstLineHeadIndent ?? 0))
		}
		return result
	}

	@Test("PR-001 Print Doc prints the title, then rows with a note as headings (deeper rows in smaller type) and rows without one as list items")
	func pr001() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			  > Note on Alpha
			  - Alpha list item
			  - Alpha heading
			    > Note on Alpha heading
			- Bravo
			""")
		defer { deleteAccountManager(accountManager) }

		let printed = outline.printDoc()
		#expect(lines(printed) == [
			Line(text: "Behavior Fixture", size: 18, indent: 0),
			Line(text: "Alpha", size: 16, indent: 0),
			Line(text: "Note on Alpha", size: 11, indent: 0),
			Line(text: "•\tAlpha list item", size: 11, indent: 20),
			Line(text: "Alpha heading", size: 14, indent: 0),
			Line(text: "Note on Alpha heading", size: 11, indent: 0),
			Line(text: "•\tBravo", size: 11, indent: 20),
		])
	}

	@Test("PR-002 Print List prints the title, then every row as an indented list item that follows the outline's numbering style")
	func pr002() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			  > Note on Alpha
			  - Alpha child
			    - Alpha grandchild
			  - Second child
			- Bravo
			""")
		defer { deleteAccountManager(accountManager) }

		func listed(_ style: Outline.NumberingStyle) -> [Line] {
			outline.numberingStyle = style
			return lines(outline.printList())
		}

		func expected(_ marks: [String]) -> [Line] {
			[
				Line(text: "Behavior Fixture", size: 18, indent: 0),
				Line(text: marks[0] + "Alpha", size: 11, indent: 0),
				Line(text: "Note on Alpha", size: 10, indent: 10),
				Line(text: marks[1] + "Alpha child", size: 11, indent: 20),
				Line(text: marks[2] + "Alpha grandchild", size: 11, indent: 40),
				Line(text: marks[3] + "Second child", size: 11, indent: 20),
				Line(text: marks[4] + "Bravo", size: 11, indent: 0),
			]
		}

		#expect(listed(.none) == expected(Array(repeating: "•\t", count: 5)))
		#expect(listed(.simple) == expected(["1.  ", "1.  ", "1.  ", "2.  ", "2.  "]))
		#expect(listed(.decimal) == expected(["1.  ", "1.1.  ", "1.1.1.  ", "1.2.  ", "2.  "]))
		#expect(listed(.legal) == expected(["I.  ", "A.  ", "1.  ", "B.  ", "II.  "]))
	}
}
