//
//  Created by Maurice Parker on 3/16/24.
//

import Foundation
import Testing
@testable import VinOutlineKit

class VOKTestCase: ErrorHandler, OutlineCommandDelegate {

	var undoManager: UndoManager!

	func presentError(_ error: any Error, title: String) {
		print("!!!!!!!!!! \(title)")
		print("!!!!!!!!!! \(error.localizedDescription)")
	}
	
	var currentCoordinates: VinOutlineKit.CursorCoordinates? {
		return nil
	}
	
	func restoreCursorPosition(_: VinOutlineKit.CursorCoordinates) {
	}

	func buildAccountManager() -> AccountManager {
		let tempDirectory = FileManager.default.temporaryDirectory
		let tempAccountDirectory = tempDirectory.appendingPathComponent("Accounts-\(UUID().uuidString)")
		return AccountManager(accountsFolderPath: tempAccountDirectory.path(), errorHandler: self)
	}
	
	func deleteAccountManager(_ accountManager: AccountManager) {
		// `deleteLocalAccount()` removes the account's folder but leaves the file presenters of its account file and of
		// its outlines' files registered with the system, so every test used to leave about three behind. A few hundred
		// of them stop the iPad simulator delivering "this file changed" notices to a new presenter, which PS-050 to
		// PS-052 wait for (the Mac copes with far more). Release the ones for this test's own folder.
		let root = accountManager.accountsFolder.resolvingSymlinksInPath().path
		for presenter in NSFileCoordinator.filePresenters {
			if let path = presenter.presentedItemURL?.resolvingSymlinksInPath().path, path.hasPrefix(root) {
				NSFileCoordinator.removeFilePresenter(presenter)
			}
		}
		accountManager.deleteLocalAccount()
	}
	
	func loadOutline(_ name: String = "StarterOutline", accountManager: AccountManager) async throws -> Outline {
		guard let opmlLocation = Bundle.module.url(forResource: "Resources/\(name)", withExtension: "opml"),
			  let outline = try await accountManager.localAccount?.importOPML(opmlLocation, tags: nil).outline else {
			fatalError()
		}
		
		outline.load()
		outline.prepareForViewing()
		outline.incrementBeingViewedCount()
		
		return outline
	}
	
	func loadOPML(_ name: String) -> String {
		guard let opmlLocation = Bundle.module.url(forResource: "Resources/\(name)", withExtension: "opml"),
			  let opml = try? String(contentsOf: opmlLocation, encoding: .utf8) else {
			fatalError()
		}
		return opml
	}
	
	func loadMarkdown(_ name: String) -> String {
		guard let markdownLocation = Bundle.module.url(forResource: "Resources/\(name)", withExtension: "md"),
			  let markdown = try? String(contentsOf: markdownLocation, encoding: .utf8) else {
			fatalError()
		}
		return markdown
	}

}
