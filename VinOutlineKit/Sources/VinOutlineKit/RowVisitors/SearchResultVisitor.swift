//
//  SearchResultVisitor.swift
//  
//
//  Created by Maurice Parker on 3/7/21.
//

import Foundation

@MainActor
final class SearchResultVisitor {
	
	let searchRegEx: NSRegularExpression?
	let isCompletedFilterOn: Bool
	let isNotesFilterOn: Bool
	var searchResultCoordinates = [SearchResultCoordinates]()
	var firstMatch = true
	
	init(searchText: String, options: Outline.SearchOptions, isCompletedFilterOn: Bool, isNotesFilterOn: Bool) {
		// The search text is literal, so escape any regular expression syntax it contains
		let escapedSearchText = NSRegularExpression.escapedPattern(for: searchText)
		// Whole words uses lookarounds instead of \b, because \b never matches next to punctuation such as the ++ in c++
		let search = options.contains(.wholeWords) ? "(?<!\\w)\(escapedSearchText)(?!\\w)" : escapedSearchText
		
		if options.contains(.caseInsensitive) {
			searchRegEx = search.searchRegEx(caseInsensitive: true)
		} else {
			searchRegEx = search.searchRegEx(caseInsensitive: false)
		}
		
		self.isCompletedFilterOn = isCompletedFilterOn
		self.isNotesFilterOn = isNotesFilterOn
	}
	
	func visitor(_ visited: Row) {
		guard !(isCompletedFilterOn && visited.isComplete ?? false), let searchRegEx else {
			return
		}
		
		if let topicText = visited.topic.map({ searchableText($0.string) }) {
			for match in searchRegEx.allMatches(in: topicText) {
				let coordinates = SearchResultCoordinates(isCurrentResult: firstMatch, row: visited, isInNotes: false, range: match.range)
				searchResultCoordinates.append(coordinates)
				
				visited.isPartOfSearchResult = true
				visited.searchResultCoordinates.add(coordinates)
				
				firstMatch = false
			}
		}
		
		if !isNotesFilterOn, let noteText = visited.note.map({ searchableText($0.string) }) {
			for match in searchRegEx.allMatches(in: noteText) {
				let coordinates = SearchResultCoordinates(isCurrentResult: firstMatch, row: visited, isInNotes: true, range: match.range)
				searchResultCoordinates.append(coordinates)

				visited.isPartOfSearchResult = true
				visited.searchResultCoordinates.add(coordinates)
				
				firstMatch = false
			}
		}
		
		visited.rows.forEach { row in
			row.visit(visitor: visitor)
		}
	}
	
	// Don't use makeSearchable here, because it trims whitespace and the match ranges must line up with the original text
	private func searchableText(_ text: String) -> String {
		return text.folding(options: .diacriticInsensitive, locale: .current)
	}
	
}
