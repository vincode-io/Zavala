//
//  InMemorySearchableIndex.swift
//  Zavala
//

import CoreSpotlight
import Foundation

/// What the test host indexes into instead of Spotlight. The items stay in memory for the run and are never
/// written anywhere, so a test can index freely without leaving entries in the real system index for the
/// throwaway documents it deletes afterwards. `AppDelegate` installs it when `TestHost.isActive`.
@MainActor
final class InMemorySearchableIndex: SearchableIndexing {

	private(set) var items = [String: CSSearchableItem]()

	/// The identifiers currently indexed. An outline's identifier is its `EntityID.description`.
	var indexedIdentifiers: Set<String> { Set(items.keys) }

	func index(_ items: [CSSearchableItem]) {
		for item in items {
			self.items[item.uniqueIdentifier] = item
		}
	}

	func delete(identifiers: [String]) {
		for identifier in identifiers {
			items.removeValue(forKey: identifier)
		}
	}

}
