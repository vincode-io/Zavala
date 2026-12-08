//
//  SearchBehaviors.swift
//  VinOutlineKitTests
//
//  SR-001..006: what a search shows and how its matches are stepped through.
//  The tests drive the same `Outline` calls that the editor's find session makes.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
@testable import VinOutlineKit

@Suite("Search")
final class SearchBehaviors: VOKTestCase {

	/// The topics of the rows on screen, in order.
	private func visible(_ outline: Outline) -> [String] {
		(outline.shadowTable ?? []).map { $0.topic?.string ?? "" }
	}

	/// Where each match is, as "topic" or "note of topic", in result order.
	private func matches(_ outline: Outline) -> [String] {
		outline.searchResultCoordinates.map { ($0.isInNotes ? "note of " : "") + ($0.row.topic?.string ?? "") }
	}

	@Test("SR-001 Searching shows only rows whose text or note contains the query, with their ancestors, and counts every match")
	func sr001() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Fruit
			  - Green apple, red apple
			  - Pear
			- Bananas
			  > An apple a day
			- Cherry
			""")
		defer { deleteAccountManager(accountManager) }

		outline.search(for: "apple", options: [])

		#expect(visible(outline) == ["Fruit", "Green apple, red apple", "Bananas"])
		#expect(matches(outline) == ["Green apple, red apple", "Green apple, red apple", "note of Bananas"])
		#expect(outline.searchResultCount == 3)
		#expect(outline.searchResultCoordinates.map(\.isCurrentResult) == [true, false, false], "The first match is the current one.")
	}

	@Test("SR-002 Search is case-sensitive unless Ignore Case is on, and Whole Words only matches a standalone word")
	func sr002() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Apple pie
			- apple tart
			- Pineapple
			- An APPLE a day
			""")
		defer { deleteAccountManager(accountManager) }

		func found(_ options: Outline.SearchOptions) -> [String] {
			outline.endSearching()
			outline.search(for: "apple", options: options)
			return matches(outline)
		}

		#expect(found([]) == ["apple tart", "Pineapple"])
		#expect(found([.caseInsensitive]) == ["Apple pie", "apple tart", "Pineapple", "An APPLE a day"])
		#expect(found([.wholeWords]) == ["apple tart"])
		#expect(found([.wholeWords, .caseInsensitive]) == ["Apple pie", "apple tart", "An APPLE a day"])
	}

	@Test("SR-003 Next and Previous move through the matches and wrap around at both ends")
	func sr003() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- one apple
			- two apple
			- three apple
			""")
		defer { deleteAccountManager(accountManager) }
		outline.search(for: "apple", options: [])

		func current() -> [Bool] { outline.searchResultCoordinates.map(\.isCurrentResult) }

		outline.nextSearchResult()
		#expect((outline.currentSearchResult, current()) == (0, [true, false, false]))
		outline.nextSearchResult()
		#expect((outline.currentSearchResult, current()) == (1, [false, true, false]))
		outline.nextSearchResult()
		#expect((outline.currentSearchResult, current()) == (2, [false, false, true]))
		outline.nextSearchResult()
		#expect((outline.currentSearchResult, current()) == (0, [true, false, false]), "Next from the last match wraps to the first.")
		outline.previousSearchResult()
		#expect((outline.currentSearchResult, current()) == (2, [false, false, true]), "Previous from the first match wraps to the last.")
		outline.previousSearchResult()
		#expect((outline.currentSearchResult, current()) == (1, [false, true, false]))
	}

	@Test("SR-004 Completed rows are skipped while Hide Completed is on, and notes are skipped while Hide Notes is on")
	func sr004() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- [x] Done apple
			- Open apple
			- Quiet
			  > apple in a note
			""")
		defer { deleteAccountManager(accountManager) }

		outline.search(for: "apple", options: [])
		#expect(matches(outline) == ["Done apple", "Open apple", "note of Quiet"])

		outline.isFilterOn = true
		outline.endSearching()
		outline.search(for: "apple", options: [])
		#expect(matches(outline) == ["Open apple"], "With both filters on, the completed row and the note are skipped.")

		outline.isNotesFiltered = false
		outline.endSearching()
		outline.search(for: "apple", options: [])
		#expect(matches(outline) == ["Open apple", "note of Quiet"], "With only Hide Completed on, notes are searched again.")

		outline.isNotesFiltered = true
		outline.isCompletedFiltered = false
		outline.endSearching()
		outline.search(for: "apple", options: [])
		#expect(matches(outline) == ["Done apple", "Open apple"], "With only Hide Notes on, completed rows are searched again.")
	}

	@Test("SR-005 An empty query shows the whole outline with no matches, and a new query replaces the earlier results")
	func sr005() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- apple
			- pear
			- plum
			""")
		defer { deleteAccountManager(accountManager) }

		outline.search(for: "", options: [])
		#expect(visible(outline) == ["apple", "pear", "plum"])
		#expect(outline.searchResultCount == 0)

		outline.search(for: "apple", options: [])
		#expect(visible(outline) == ["apple"])
		#expect(matches(outline) == ["apple"])

		outline.search(for: "pear", options: [])
		#expect(visible(outline) == ["pear"])
		#expect(matches(outline) == ["pear"])

		outline.search(for: "", options: [])
		#expect(visible(outline) == ["apple", "pear", "plum"])
		#expect(outline.searchResultCount == 0)
	}

	@Test("SR-006 Ending the search brings back the whole outline, with collapsed rows collapsed")
	func sr006() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- (+) Fruit
			  - Green apple
			- Veg
			- Tree
			""")
		defer { deleteAccountManager(accountManager) }
		#expect(visible(outline) == ["Fruit", "Veg", "Tree"])

		outline.search(for: "apple", options: [])
		#expect(visible(outline) == ["Fruit", "Green apple"], "While searching, a match inside a collapsed row is shown.")

		outline.endSearching()
		#expect(visible(outline) == ["Fruit", "Veg", "Tree"])
		#expect(outline.isSearching == .notSearching)
	}

	/// Replaces the current match the way the editor's Replace button does.
	private func replaceCurrent(_ outline: Outline, with text: String) {
		let coordinate = outline.searchResultCoordinates[outline.currentSearchResult]
		ReplaceSearchResultCommand(actionName: "Replace", undoManager: undoManager, delegate: self, outline: outline,
								   coordinates: [coordinate], replacementText: text).execute()
	}

	/// Replaces every match the way the editor's Replace All button does.
	private func replaceAll(_ outline: Outline, with text: String) {
		ReplaceSearchResultCommand(actionName: "Replace", undoManager: undoManager, delegate: self, outline: outline,
								   coordinates: outline.searchResultCoordinates, replacementText: text).execute()
	}

	@Test("SR-007 Replace changes the current match, in a topic or a note, and that match can't be replaced a second time")
	func sr007() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- one apple
			- two
			  > an apple note
			""")
		defer { deleteAccountManager(accountManager) }
		outline.search(for: "apple", options: [])
		outline.nextSearchResult()
		#expect(outline.isCurrentSearchResultReplacable)

		replaceCurrent(outline, with: "pear")
		expectOutline(outline, """
			- one pear
			- two
			  > an apple note
			""")
		#expect(!outline.isCurrentSearchResultReplacable, "The replaced match can't be replaced again.")

		outline.nextSearchResult()
		#expect(outline.isCurrentSearchResultReplacable)
		replaceCurrent(outline, with: "pear")
		expectOutline(outline, """
			- one pear
			- two
			  > an pear note
			""")
	}

	@Test("SR-008 Replace All changes every match, in topics and notes, in one step")
	func sr008() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- one apple
			- two
			  > an apple note
			  - apple three
			""")
		defer { deleteAccountManager(accountManager) }
		outline.search(for: "apple", options: [])
		undoManager.removeAllActions()

		replaceAll(outline, with: "pear")

		expectEdit(outline, before: """
			- one apple
			- two
			  > an apple note
			  - apple three
			""", after: """
			- one pear
			- two
			  > an pear note
			  - pear three
			""")
	}

	@Test("SR-009 Undo puts back the text that Replace and Replace All changed, and redo changes it again")
	func sr009() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- one apple
			- apple two
			""")
		defer { deleteAccountManager(accountManager) }
		outline.search(for: "apple", options: [])
		outline.nextSearchResult()
		undoManager.removeAllActions()

		replaceCurrent(outline, with: "pear")
		expectEdit(outline, before: """
			- one apple
			- apple two
			""", after: """
			- one pear
			- apple two
			""")
		undoManager.undo()
		#expect(outline.isCurrentSearchResultReplacable, "After undo, the match can be replaced again.")

		undoManager.removeAllActions()
		replaceAll(outline, with: "plum")
		expectEdit(outline, before: """
			- one apple
			- apple two
			""", after: """
			- one plum
			- plum two
			""")
	}

	@Test("SR-010 A search finds text that differs only by accents: \"cafe\" finds \"caf\u{E9}\", and \"caf\u{E9}\" finds it with Ignore Case on")
	func sr010() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- A caf\u{E9} stop
			- A cafe stop
			""")
		defer { deleteAccountManager(accountManager) }
		let both = ["A caf\u{E9} stop", "A cafe stop"]

		outline.search(for: "cafe", options: [.caseInsensitive])
		#expect(matches(outline) == both)

		// Accents in the rows are ignored whether or not Ignore Case is on.
		outline.endSearching()
		outline.search(for: "cafe", options: [])
		#expect(matches(outline) == both)

		outline.endSearching()
		outline.search(for: "caf\u{E9}", options: [.caseInsensitive])
		#expect(matches(outline) == both)

		// Without Ignore Case the accent in the query is kept, but the rows are searched without accents,
		// so the row that has the accented word isn't found.
		outline.endSearching()
		outline.search(for: "caf\u{E9}", options: [])
		withKnownIssue("ZB-021 Without Ignore Case, the rows are searched without accents but the query keeps them, so an accented word finds nothing") {
			#expect(matches(outline).contains("A caf\u{E9} stop"))
		}
	}

	@Test("SR-012 Replace All changes every match in a row that has more than one, whatever the replacement's length")
	func sr012() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- apple and apple
			""")
		defer { deleteAccountManager(accountManager) }
		outline.search(for: "apple", options: [])

		// With a replacement of the same length every position still holds, and both matches change.
		replaceAll(outline, with: "mango")
		expectOutline(outline, """
			- mango and mango
			""")
		undoManager.undo()
		expectOutline(outline, """
			- apple and apple
			""")

		// With a longer or shorter replacement, the second match moves with the length change and is still replaced. (#345)
		replaceAll(outline, with: "banana")
		expectOutline(outline, """
			- banana and banana
			""")
		undoManager.undo()
		expectOutline(outline, """
			- apple and apple
			""")

		replaceAll(outline, with: "b")
		expectOutline(outline, """
			- b and b
			""")
		undoManager.undo()
		expectOutline(outline, """
			- apple and apple
			""")
	}

	@Test("SR-015 Replace changes the right word when an earlier match in the same row was already replaced")
	func sr015() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- apple and apple
			""")
		defer { deleteAccountManager(accountManager) }
		outline.search(for: "apple", options: [])
		outline.nextSearchResult()

		replaceCurrent(outline, with: "banana")
		expectOutline(outline, """
			- banana and apple
			""")

		outline.nextSearchResult()
		replaceCurrent(outline, with: "b")
		expectOutline(outline, """
			- banana and b
			""")
	}

	@Test("SR-013 The search text is matched as typed, including characters such as + . ( ?")
	func sr013() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- 1+1=2
			- a.c
			- abc
			- c++ code
			""")
		defer { deleteAccountManager(accountManager) }

		outline.search(for: "code", options: [])
		#expect(matches(outline) == ["c++ code"], "Control: plain words are found.")

		outline.endSearching()
		outline.search(for: "1+1", options: [])
		#expect(matches(outline) == ["1+1=2"])

		outline.endSearching()
		outline.search(for: "a.c", options: [])
		#expect(matches(outline) == ["a.c"])

		outline.endSearching()
		outline.search(for: "c++", options: [])
		#expect(matches(outline) == ["c++ code"])

		outline.endSearching()
		outline.search(for: "c++", options: [.wholeWords])
		#expect(matches(outline) == ["c++ code"], "Whole words works when the search text ends with punctuation.")

		outline.endSearching()
		outline.search(for: "a.c", options: [.wholeWords])
		#expect(matches(outline) == ["a.c"])
	}

	@Test("SR-014 Matches are found at their real position in the text, even when the text starts with spaces")
	func sr014() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- apple
			""")
		defer { deleteAccountManager(accountManager) }
		let row = try outline.row(titled: "apple")
		row.topic = NSAttributedString(string: "  apple pie")

		outline.search(for: "apple", options: [])

		#expect(matches(outline) == ["  apple pie"], "Control: the row is found.")
		withKnownIssue("ZB-020 Matches are found in the trimmed text, so their positions are off by the leading spaces") {
			#expect(outline.searchResultCoordinates.map(\.range) == [NSRange(location: 2, length: 5)])
		}
	}

}
