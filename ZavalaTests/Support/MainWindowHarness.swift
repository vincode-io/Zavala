//
//  MainWindowHarness.swift
//  ZavalaTests
//
//  A main window (the three-column split view) built the way SceneDelegate does, for the L2 tests that need
//  more than the editor: history (Back/Forward and the recent list) and lock (which menu commands a window
//  offers for the outlines it shows).
//

import Foundation
import Testing
import UIKit
@testable import VinOutlineKit
@testable import Zavala

@MainActor
final class MainWindowHarness {

	let split: MainSplitViewController
	private let collections: CollectionsViewController
	private let documentsList: DocumentsViewController
	private let window: UIWindow
	let account: Account
	private(set) var documents: [Document]
	/// Whether `close()` deletes the documents; false for a window opened on another window's documents.
	private let ownsDocuments: Bool

	private init(split: MainSplitViewController, collections: CollectionsViewController, documentsList: DocumentsViewController,
				 window: UIWindow, account: Account, documents: [Document], ownsDocuments: Bool) {
		self.ownsDocuments = ownsDocuments
		self.split = split
		self.collections = collections
		self.documentsList = documentsList
		self.window = window
		self.account = account
		self.documents = documents
	}

	/// A main window showing All Documents, with one new empty outline per title, or, with `sharing`, the documents
	/// of another window (a second window of the same app, as after a relaunch).
	static func open(_ titles: [String], sharing other: MainWindowHarness? = nil, sourceLocation: SourceLocation = #_sourceLocation) async throws -> MainWindowHarness {
		#expect(TestHost.isActive, "History tests must run in the isolated test host", sourceLocation: sourceLocation)
		let account = try #require(appDelegate.accountManager.localAccount, sourceLocation: sourceLocation)
		let documents = other?.documents ?? titles.map { account.createOutline(title: $0) }

		let scene = try #require(UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
								 "No window scene in the test host", sourceLocation: sourceLocation)
		let window = UIWindow(windowScene: scene)
		window.frame = CGRect(x: 0, y: 0, width: 1200, height: 800)
		let split = MainSplitViewController(style: .tripleColumn)
		let collections = CollectionsViewController(collectionViewLayout: .init())
		let documentsList = DocumentsViewController(collectionViewLayout: .init())
		split.setViewController(collections, for: .primary)
		split.setViewController(documentsList, for: .supplementary)
		split.setViewController(EditorViewController(), for: .secondary)
		window.rootViewController = split
		window.makeKeyAndVisible()
		split.startUp()

		let harness = MainWindowHarness(split: split, collections: collections, documentsList: documentsList,
									 window: window, account: account, documents: documents, ownsDocuments: other == nil)
		// The collections list builds its data source when its view loads.
		collections.loadViewIfNeeded()
		documentsList.loadViewIfNeeded()
		await harness.settle()
		await collections.selectDocumentContainers([AllDocuments(account: account)], isNavigationBranch: false, animated: false)
		try await harness.waitUntil("All Documents lists the new outlines", sourceLocation: sourceLocation) {
			let existing = account.documents ?? []
			return documents.filter { existing.contains($0) }.allSatisfy { documentsList.documents.contains($0) }
		}
		return harness
	}

	func document(_ title: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> Document {
		try #require(documents.first { $0.outline?.title == title }, "No outline titled \"\(title)\"", sourceLocation: sourceLocation)
	}

	/// The title of the outline the editor shows.
	var shownTitle: String? { split.editorViewController?.outline?.title }

	/// Selects a document in the documents list, as clicking it does.
	func open(_ title: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let document = try document(title, sourceLocation: sourceLocation)
		documentsList.openDocument(document, animated: true)
		try await waitUntil("the editor shows \"\(title)\"", sourceLocation: sourceLocation) { shownTitle == title }
	}

	/// The lock symbol the documents list draws beside a title: `.lock` while the outline's lock session is
	/// closed, `.lockOpen` while it is open, and nothing at all for an outline that isn't locked.
	func lockBadge(_ title: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> UIImage? {
		let document = try document(title, sourceLocation: sourceLocation)
		let index = try #require(documentsList.documents.firstIndex(of: document),
								 "\"\(title)\" isn't in the documents list", sourceLocation: sourceLocation)
		documentsList.collectionView.layoutIfNeeded()
		let cell = try #require(documentsList.collectionView.cellForItem(at: IndexPath(row: index, section: 0)),
								"\"\(title)\" has no cell", sourceLocation: sourceLocation)
		guard let text = (cell.contentConfiguration as? UIListContentConfiguration)?.attributedText else { return nil }
		var badge: UIImage?
		text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, _ in
			if let image = (value as? NSTextAttachment)?.image, image === UIImage.lock || image === UIImage.lockOpen {
				badge = image
			}
		}
		return badge
	}

	var canGoBack: Bool { split.canPerformAction(.goBackwardOne, withSender: nil) }
	var canGoForward: Bool { split.canPerformAction(.goForwardOne, withSender: nil) }

	/// The titles on the Back menu, nearest first.
	var backTitles: [String] { split.editorViewControllerGoBackwardStack.map { $0.document?.title ?? "" } }
	/// The titles on the Forward menu, nearest first.
	var forwardTitles: [String] { split.editorViewControllerGoForwardStack.map { $0.document?.title ?? "" } }

	/// Back (the menu command), then waits for the editor to show `title`.
	func goBack(to title: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		split.goBackwardOne(nil)
		try await waitUntil("Back shows \"\(title)\"", sourceLocation: sourceLocation) { shownTitle == title }
		await settle()
	}

	/// Forward (the menu command), then waits for the editor to show `title`.
	func goForward(to title: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		split.goForwardOne(nil)
		try await waitUntil("Forward shows \"\(title)\"", sourceLocation: sourceLocation) { shownTitle == title }
		await settle()
	}

	func close() async {
		// Leave nothing focused: a text view left first responder in a hidden window would keep the keyboard from
		// the next test's editor on iPad.
		split.editorViewController?.open(nil, saveCurrentOutline: false)
		UIResponder.currentFirstResponder?.resignFirstResponder()
		if ownsDocuments {
			for document in documents {
				account.deleteDocument(document)
			}
		}
		// The three lists and the split view listen for account changes; once this test is over they must not react
		// to the documents other tests create.
		for controller in [split, collections, documentsList, split.editorViewController].compactMap({ $0 }) {
			NotificationCenter.default.removeObserver(controller)
		}
		window.isHidden = true
		window.rootViewController = nil
		await settle()
	}

	func settle() async {
		for _ in 0..<3 {
			window.layoutIfNeeded()
			await Task.yield()
			try? await Task.sleep(for: .milliseconds(10))
		}
	}

	func waitUntil(_ what: String, timeout: Duration = .seconds(5), sourceLocation: SourceLocation = #_sourceLocation, _ condition: () -> Bool) async throws {
		let deadline = ContinuousClock.now + timeout
		while !condition() {
			if ContinuousClock.now > deadline {
				Issue.record("Timed out waiting until \(what)", sourceLocation: sourceLocation)
				throw CancellationError()
			}
			await settle()
		}
	}
}
