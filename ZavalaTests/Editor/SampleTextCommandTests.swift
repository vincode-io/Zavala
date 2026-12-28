//
//  SampleTextCommandTests.swift
//  ZavalaTests
//
//  The sample-text commands, checked from values alone: what each command parses to, and the rows it makes.
//

import Testing
@testable import Zavala

@Suite("Sample text commands")
struct SampleTextCommandTests {

	@Test("=rand() and =lorem() with no arguments use Word's defaults of three paragraphs of three lines")
	func defaultsMatchWord() {
		#expect(SampleTextCommand("=rand()") == .rand(paragraphs: 3, lines: 3))
		#expect(SampleTextCommand("=lorem()") == .lorem(paragraphs: 3, lines: 3))
	}

	@Test("Arguments are paragraphs, then lines, and a single argument leaves the lines at the default")
	func argumentsAreParagraphsThenLines() {
		#expect(SampleTextCommand("=rand(1)") == .rand(paragraphs: 1, lines: 3))
		#expect(SampleTextCommand("=rand(10,10)") == .rand(paragraphs: 10, lines: 10))
		#expect(SampleTextCommand("=lorem(2, 4)") == .lorem(paragraphs: 2, lines: 4))
	}

	@Test("=nato() is a command with no arguments")
	func natoTakesNoArguments() {
		#expect(SampleTextCommand("=nato()") == .nato)
		#expect(SampleTextCommand("  =nato()  ") == .nato)
		#expect(SampleTextCommand("=nato(3)") == nil)
	}

	@Test("=mary() is a command with no arguments that makes one row holding the word")
	func maryTypesOneWord() {
		#expect(SampleTextCommand("=mary()") == .maryWord)
		#expect(SampleTextCommand("=mary(2)") == nil)
		#expect(SampleTextCommand.maryWord.rows == ["Supercalifragilisticexpialidocious"])
	}

	@Test("Text that isn't a complete command is not one, so Return still works as usual")
	func notACommand() {
		#expect(SampleTextCommand("Alpha") == nil)
		#expect(SampleTextCommand("=rand(") == nil)
		#expect(SampleTextCommand("=rand(0)") == nil)
		#expect(SampleTextCommand("=rand(a,2)") == nil)
		#expect(SampleTextCommand("=rand(1,2,3)") == nil)
		#expect(SampleTextCommand("=unknown()") == nil)
		#expect(SampleTextCommand("rand()") == nil)
	}

	@Test("=nato() makes 26 rows, one for each letter of the alphabet, in order")
	func natoMakes26Words() {
		let rows = SampleTextCommand.nato.rows
		#expect(rows.count == 26)
		#expect(rows.first == "Alfa")
		#expect(rows[1] == "Bravo")
		#expect(rows.last == "Zulu")
	}

	@Test("A command makes one row per paragraph, each joined from its lines")
	func paragraphsBecomeRows() {
		let rows = SampleTextCommand.rand(paragraphs: 2, lines: 3).rows
		#expect(rows.count == 2)

		// Each paragraph has its lines as sentences, joined with spaces, and the next paragraph takes the next sentences.
		let first = rows[0].split(separator: ".").count
		#expect(first == 3)
		#expect(rows[0] != rows[1])
	}

	@Test("=rand(1) is one row with three lines, as Word inserts")
	func randOneParagraph() {
		let rows = SampleTextCommand.rand(paragraphs: 1, lines: 3).rows
		#expect(rows.count == 1)
		#expect(rows[0].hasPrefix("Zavala turns a plain list of ideas into an outline you can reshape at any time."))
	}
}

@MainActor
@Suite("Sample text in the editor", .serialized)
struct SampleTextEditorTests {

	@Test("Pressing Return on =nato() replaces the row with the alphabet, one sibling row for each word")
	func natoExpandsToSiblingRows() async throws {
		let editor = try await EditorHarness.open("""
		- Before
		- =nato()
		- After
		""")
		try await editor.placeCursor(in: "=nato()", at: 7)
		try await editor.type("\n")
		try await editor.waitUntil("the alphabet has replaced the command") {
			editor.visibleTitles.contains("Zulu")
		}

		let titles = editor.visibleTitles
		#expect(!titles.contains("=nato()"))
		#expect(titles.first == "Before")
		#expect(titles.last == "After")
		let start = try #require(titles.firstIndex(of: "Alfa"))
		#expect(Array(titles[start..<start + 26]) == SampleTextCommand.natoWords)

		await editor.close()
	}

	@Test("Pressing Return on =lorem(2,2) makes two paragraph rows at the same level, each with two sentences")
	func loremExpandsToParagraphRows() async throws {
		let editor = try await EditorHarness.open("""
		- Before
		- =lorem(2,2)
		- After
		""")
		try await editor.placeCursor(in: "=lorem(2,2)", at: 11)
		try await editor.type("\n")
		try await editor.waitUntil("the paragraphs have replaced the command") {
			editor.visibleTitles.count == 4
		}

		let titles = editor.visibleTitles
		#expect(titles == ["Before"] + SampleTextCommand.lorem(paragraphs: 2, lines: 2).rows + ["After"])

		await editor.close()
	}
}
