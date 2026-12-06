//
//  PersistencePresenterBehaviors.swift
//  VinOutlineKitTests
//
//  PS-060: deleting an account lets go of the system's file presenters for its files. Sentences live in
//  planning/behaviors/BEHAVIORS.md.
//

import CloudKit
import Foundation
import Testing
@testable import VinOutlineKit

@Suite("Persistence: file presenters")
final class PersistencePresenterBehaviors: VOKTestCase {

	/// The kinds of file presenter the system holds for files in this account manager's folder, sorted.
	private func presenters(under accountManager: AccountManager) -> [String] {
		let root = accountManager.accountsFolder.resolvingSymlinksInPath().path
		return NSFileCoordinator.filePresenters
			.filter { $0.presentedItemURL?.resolvingSymlinksInPath().path.hasPrefix(root) ?? false }
			.map { String(describing: type(of: $0)) }
			.sorted()
	}

	@Test("PS-060 Deleting an account releases the system's file presenters for its account file and for its outlines' files")
	func ps060() async throws {
		// The local account.
		let (outline, accountManager) = try await makeOutline("""
			- Alpha
			- Bravo
			""")
		defer { deleteAccountManager(accountManager) }
		await outline.forceSave()

		let before = presenters(under: accountManager)
		#expect(before.contains("AccountFile") && before.contains("RowsFile"),
				"Control: the account and its open outline have presenters registered (\(before))")
		accountManager.deleteLocalAccount()
		#expect(presenters(under: accountManager).isEmpty, "presenters are still registered after the account was deleted: \(presenters(under: accountManager))")

		// The iCloud account.
		let (_, _, cloudKitManager) = try await makeCloudKitOutline("- Charlie")
		defer { deleteAccountManager(cloudKitManager) }
		let withCloudKit = presenters(under: cloudKitManager)
		#expect(withCloudKit.contains("RowsFile"), "Control: the iCloud account's outline has a presenter registered (\(withCloudKit))")
		cloudKitManager.deleteCloudKitAccount()
		let after = presenters(under: cloudKitManager)
		#expect(!after.contains("RowsFile") && !after.contains("ImagesFile"), "the iCloud account's outline files still have presenters after it was deleted: \(after)")
	}
}
