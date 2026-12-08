//
//  Created by Maurice Parker on 1/26/24.
//

import Foundation

public final class ReplaceSearchResultCommand: OutlineCommand {

	private let coordinates: [SearchResultCoordinates]
	private let replacementText: String
	private var oldRowStrings = [(Row, RowStrings)]()
	private var oldRanges = [(SearchResultCoordinates, NSRange)]()

	public init(actionName: String,
				undoManager: UndoManager,
				delegate: OutlineCommandDelegate,
				outline: Outline,
				coordinates: [SearchResultCoordinates],
				replacementText: String) {

		self.coordinates = coordinates
		self.replacementText = replacementText
		
		for coordinate in coordinates {
			oldRowStrings.append((coordinate.row, coordinate.row.rowStrings))
		}
		
		// Replacing can move the other matches in the affected rows, so remember all of their ranges.
		let rows = Set(coordinates.map(\.row))
		for coordinate in outline.searchResultCoordinates + coordinates where rows.contains(coordinate.row) {
			oldRanges.append((coordinate, coordinate.range))
		}

		super.init(actionName: actionName, undoManager: undoManager, delegate: delegate, outline: outline)

	}
	
	public override func perform() {
		outline.replaceSearchResults(coordinates, with: replacementText)
	}
	
	public override func undo() {
		for (coordinate, range) in oldRanges {
			coordinate.range = range
		}
		
		for (row, rowStrings) in oldRowStrings {
			outline.updateRow(row, rowStrings: rowStrings, applyChanges: true)
		}
	}
	
}
