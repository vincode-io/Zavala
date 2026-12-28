//
//  SampleTextCommand.swift
//  Zavala
//
//  Sample-text commands that a row can hold, as Microsoft Word does: =rand() and =lorem() give sample paragraphs,
//  =nato() gives the NATO phonetic alphabet, one row per word, and =mary() types out one long word. The command is
//  replaced when Return is pressed.
//  This is plain text with no UIKit, so it can be tested from values alone.
//
//  Word's syntax is =rand(p,l) and =lorem(p,l), where p is the number of paragraphs and l the number of lines in each.
//  Here each paragraph is one row, and its lines are joined with spaces.
//

import Foundation

enum SampleTextCommand: Equatable {

	/// Sample paragraphs in the Word style: `paragraphs` rows, each with `lines` sentences.
	case rand(paragraphs: Int, lines: Int)

	/// Lorem ipsum paragraphs: `paragraphs` rows, each with `lines` sentences.
	case lorem(paragraphs: Int, lines: Int)

	/// The NATO phonetic alphabet, one row per word.
	case nato

	/// One row holding "Supercalifragilisticexpialidocious".
	case maryWord

	/// The defaults Word uses for an argument list that leaves a value out.
	static let defaultParagraphs = 3
	static let defaultLines = 3

	/// Parses a whole row's text, such as "=rand(10,10)". Surrounding spaces are ignored. Anything else, including a
	/// command with arguments that aren't positive numbers, is not a command and returns nil.
	init?(_ text: String) {
		let trimmed = text.trimmingCharacters(in: .whitespaces)
		guard trimmed.hasPrefix("="), trimmed.hasSuffix(")"), let open = trimmed.firstIndex(of: "(") else { return nil }

		let name = trimmed[trimmed.index(after: trimmed.startIndex)..<open]
		let argumentText = trimmed[trimmed.index(after: open)..<trimmed.index(before: trimmed.endIndex)]
		let arguments = argumentText.trimmingCharacters(in: .whitespaces).isEmpty
			? []
			: argumentText.split(separator: ",", omittingEmptySubsequences: false).map { Int($0.trimmingCharacters(in: .whitespaces)) }
		guard arguments.allSatisfy({ $0 != nil && $0! > 0 }), arguments.count <= 2 else { return nil }
		let values = arguments.map { $0! }

		switch name {
		case "rand":
			self = .rand(paragraphs: values.first ?? Self.defaultParagraphs, lines: values.dropFirst().first ?? Self.defaultLines)
		case "lorem":
			self = .lorem(paragraphs: values.first ?? Self.defaultParagraphs, lines: values.dropFirst().first ?? Self.defaultLines)
		case "nato" where values.isEmpty:
			self = .nato
		case "mary" where values.isEmpty:
			self = .maryWord
		default:
			return nil
		}
	}

	/// The text of each row the command makes, in order.
	var rows: [String] {
		switch self {
		case .rand(let paragraphs, let lines):
			return Self.paragraphs(count: paragraphs, lines: lines, from: Self.randSentences)
		case .lorem(let paragraphs, let lines):
			return Self.paragraphs(count: paragraphs, lines: lines, from: Self.loremSentences)
		case .nato:
			return Self.natoWords
		case .maryWord:
			return [Self.maryText]
		}
	}

	/// Paragraph `p` takes the next `lines` sentences in order, so paragraphs don't repeat each other.
	private static func paragraphs(count: Int, lines: Int, from sentences: [String]) -> [String] {
		(0..<count).map { paragraph in
			(0..<lines).map { line in
				sentences[(paragraph * lines + line) % sentences.count]
			}.joined(separator: " ")
		}
	}

	/// Sample sentences for =rand(), written for Zavala. They don't reproduce Microsoft's text.
	static let randSentences = [
		"Zavala turns a plain list of ideas into an outline you can reshape at any time.",
		"Each row is a topic, and every topic can hold children, notes, and tags.",
		"In tree layout, each level of the outline gets its own column, so the structure is visible at a glance.",
		"Drag a column divider to widen the column, or double-click the divider to fit its longest first word.",
		"Press Return at the end of a row to add a sibling, and Tab to move a row under the row above it.",
		"Notes stay out of the way until you reveal them, so the outline is easy to scan.",
	]

	/// Standard lorem ipsum sentences for =lorem().
	static let loremSentences = [
		"Lorem ipsum dolor sit amet, consectetur adipiscing elit.",
		"Sed ut perspiciatis unde omnis iste natus error sit voluptatem accusantium doloremque laudantium.",
		"Nemo enim ipsam voluptatem quia voluptas sit aspernatur aut odit aut fugit.",
		"Neque porro quisquam est, qui dolorem ipsum quia dolor sit amet.",
		"Ut enim ad minima veniam, quis nostrum exercitationem ullam corporis suscipit laboriosam.",
		"Duis aute irure dolor in reprehenderit in voluptate velit esse cillum dolore.",
	]

	/// The NATO phonetic alphabet, A to Z.
	static let natoWords = [
		"Alfa", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel", "India", "Juliett", "Kilo", "Lima", "Mike",
		"November", "Oscar", "Papa", "Quebec", "Romeo", "Sierra", "Tango", "Uniform", "Victor", "Whiskey", "X-ray", "Yankee", "Zulu",
	]

	/// The word =mary() types out.
	static let maryText = "Supercalifragilisticexpialidocious"
}
