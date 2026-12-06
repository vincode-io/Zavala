//
//  LinkBehaviors.swift
//  VinOutlineKitTests
//
//  LK-005..007 and BL-001, BL-004, BL-005: links in rows (created automatically, titles replaced, links to other
//  documents) and the backlinks that follow from them.
//  Row text is changed the way typing does it: through `updateRowStrings`.
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Network
import Testing
@testable import VinOutlineKit

/// A web server on the local machine that answers every request with a page with a title, and counts the requests.
final class TitleServer: @unchecked Sendable {
	private let listener: NWListener
	private let counter: Counter
	let port: UInt16

	var requests: Int { counter.value }

	private final class Counter: @unchecked Sendable {
		private let lock = NSLock()
		private var count = 0
		var value: Int { lock.withLock { count } }
		func increment() { lock.withLock { count += 1 } }
	}

	private final class Once: @unchecked Sendable {
		private let lock = NSLock()
		private var done = false
		func run(_ body: () -> Void) {
			lock.lock(); defer { lock.unlock() }
			guard !done else { return }
			done = true
			body()
		}
	}

	init(title: String) async throws {
		let listener = try NWListener(using: .tcp, on: .any)
		self.listener = listener
		let page = "<html><head><title>\(title)</title></head><body>Hello</body></html>"
		let response = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(page.utf8.count)\r\nConnection: close\r\n\r\n\(page)"
		let counter = Counter()
		self.counter = counter
		listener.newConnectionHandler = { connection in
			connection.start(queue: .global())
			connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { _, _, _, _ in
				counter.increment()
				connection.send(content: Data(response.utf8), contentContext: .finalMessage, isComplete: true,
								completion: .contentProcessed { _ in connection.cancel() })
			}
		}
		let once = Once()
		port = try await withCheckedThrowingContinuation { continuation in
			listener.stateUpdateHandler = { state in
				switch state {
				case .ready:
					once.run { continuation.resume(returning: listener.port?.rawValue ?? 0) }
				case .failed(let error):
					once.run { continuation.resume(throwing: error) }
				default:
					break
				}
			}
			listener.start(queue: .global())
		}
	}

	func stop() {
		listener.cancel()
	}

	func url(_ path: String = "/page") -> URL {
		URL(string: "http://127.0.0.1:\(port)\(path)")!
	}
}

@Suite("Links and backlinks")
final class LinkBehaviors: VOKTestCase {

	/// The text with a link on all of it.
	private func linked(_ text: String, to url: URL) -> NSAttributedString {
		NSAttributedString(string: text, attributes: [.link: url])
	}

	/// The links in a row's topic, as (text, url) pairs.
	private func links(in text: NSAttributedString?) -> [String] {
		guard let text else { return [] }
		var found = [String]()
		text.enumerateAttribute(.link, in: NSRange(location: 0, length: text.length)) { value, range, _ in
			if let url = value as? URL {
				found.append("\(text.attributedSubstring(from: range).string) -> \(url.absoluteString)")
			}
		}
		return found
	}

	/// An outline with one row whose topic is `topic`, in the same account as the others.
	private func addOutline(_ title: String, topic: String, to accountManager: AccountManager) async throws -> Outline {
		let account = try #require(accountManager.localAccount)
		let nodes = try OutlineSnapshot.parse("- \(topic)")
		let document = try await account.importOPML(Data(OutlineSnapshot.opml(nodes).utf8), tags: nil)
		let outline = try #require(document.outline)
		outline.load()
		outline.prepareForViewing()
		outline.incrementBeingViewedCount()
		return outline
	}

	/// Changes a row's text the way typing does.
	private func update(_ outline: Outline, _ row: Row, _ strings: RowStrings) {
		let isInNotes: Bool
		switch strings {
		case .note, .noteMarkdown: isInNotes = true
		default: isInNotes = false
		}
		TextChangedCommand(actionName: "Typing", undoManager: undoManager, delegate: self, outline: outline,
						   row: row, rowStrings: strings, isInNotes: isInNotes, selection: NSRange(location: 0, length: 0)).execute()
	}

	/// Waits for a condition that a background fetch makes true.
	private func waitUntil(_ what: String, timeout: Duration = .seconds(10), sourceLocation: SourceLocation = #_sourceLocation, _ condition: () -> Bool) async throws {
		let deadline = ContinuousClock.now + timeout
		while !condition() {
			if ContinuousClock.now > deadline {
				Issue.record("Timed out waiting until \(what)", sourceLocation: sourceLocation)
				throw CancellationError()
			}
			try await Task.sleep(for: .milliseconds(50))
		}
	}

	@Test("LK-005 With create-links-automatically on, URLs and email addresses typed in a row become links; with it off they stay plain; each outline has its own setting")
	func lk005() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Plain
			""")
		defer { deleteAccountManager(accountManager) }
		let other = try await addOutline("Other", topic: "Plain", to: accountManager)
		let row = try outline.row(titled: "Plain")
		let otherRow = try other.row(titled: "Plain")
		let typed = NSAttributedString(string: "Visit https://example.com/page or write to me@example.com")

		update(outline, row, .topic(typed))
		#expect(links(in: row.topic) == ["https://example.com/page -> https://example.com/page",
										 "me@example.com -> mailto:me@example.com"])

		// Turning it off for this outline leaves the text plain, and the other outline still links.
		outline.automaticallyCreateLinks = false
		update(outline, row, .topic(typed))
		#expect(links(in: row.topic) == [])
		#expect(row.topic?.string == "Visit https://example.com/page or write to me@example.com")

		update(other, otherRow, .topic(typed))
		#expect(links(in: otherRow.topic).count == 2)

		// The note is handled the same way.
		outline.automaticallyCreateLinks = true
		update(outline, row, .note(typed))
		#expect(links(in: row.note).count == 2)
	}

	@Test("LK-006 With change-link-titles on, a link whose text is its URL gets the page's title; links with other text are left alone; with it off nothing is fetched")
	func lk006() async throws {
		let server = try await TitleServer(title: "Fetched Title")
		defer { server.stop() }
		let (outline, accountManager) = try await makeOutline("""
			- Row
			""")
		defer { deleteAccountManager(accountManager) }
		let row = try outline.row(titled: "Row")
		let url = server.url()

		// On: the URL text becomes the page's title, still linked to the same URL.
		outline.automaticallyChangeLinkTitles = true
		update(outline, row, .topic(linked(url.absoluteString, to: url)))
		try await waitUntil("the title replaces the URL") { row.topic?.string == "Fetched Title" }
		#expect(links(in: row.topic) == ["Fetched Title -> \(url.absoluteString)"])

		// On, but the link's text is not its URL: the page is looked up, but the text stays.
		let before = server.requests
		update(outline, row, .topic(linked("click here", to: url)))
		try await waitUntil("the page is looked up") { server.requests > before }
		try await Task.sleep(for: .milliseconds(500))
		#expect(row.topic?.string == "click here")

		// Off: nothing is fetched and the URL stays as it is.
		outline.automaticallyChangeLinkTitles = false
		let beforeOff = server.requests
		update(outline, row, .topic(linked(url.absoluteString, to: url)))
		try await Task.sleep(for: .milliseconds(1000))
		#expect(server.requests == beforeOff)
		#expect(row.topic?.string == url.absoluteString)
	}

	@Test("LK-007 A link to a document adds it to the outline's document links; removing the link or its text removes it, in a topic or a note")
	func lk007() async throws {
		let (outline, accountManager) = try await makeOutline("""
			- Row
			""")
		defer { deleteAccountManager(accountManager) }
		let target = try await addOutline("Target", topic: "Target row", to: accountManager)
		let row = try outline.row(titled: "Row")
		let url = try #require(target.id.url)
		#expect(outline.documentLinks ?? [] == [])

		// Topic: link added, then the link cleared while the text stays.
		update(outline, row, .topic(linked("Row", to: url)))
		#expect(outline.documentLinks == [target.id])
		update(outline, row, .topic(NSAttributedString(string: "Row")))
		#expect(outline.documentLinks ?? [] == [])

		// Note: link added, then its text deleted.
		update(outline, row, .note(linked("see Target", to: url)))
		#expect(outline.documentLinks == [target.id])
		update(outline, row, .note(nil))
		#expect(outline.documentLinks ?? [] == [])

		// Both at once: two links to the same document are both counted, and each removal takes one away.
		update(outline, row, .both(linked("Row", to: url), linked("see Target", to: url)))
		#expect(outline.documentLinks == [target.id, target.id])
		update(outline, row, .topic(NSAttributedString(string: "Row")))
		#expect(outline.documentLinks == [target.id])
	}

	@Test("BL-001 When outline A links to outline B, B lists A as a backlink; removing the last link to B removes it")
	func bl001() async throws {
		let (a, accountManager) = try await makeOutline("""
			- Row
			""")
		defer { deleteAccountManager(accountManager) }
		let b = try await addOutline("B", topic: "B row", to: accountManager)
		let row = try a.row(titled: "Row")
		let url = try #require(b.id.url)
		#expect(b.documentBacklinks ?? [] == [])

		update(a, row, .topic(linked("Row", to: url)))
		#expect(b.documentBacklinks == [a.id])

		// A second link from A to B: removing one leaves the backlink; removing the last one removes it.
		update(a, row, .both(linked("Row", to: url), linked("again", to: url)))
		update(a, row, .note(nil))
		#expect(b.documentBacklinks == [a.id], "The topic still links to B.")
		update(a, row, .topic(NSAttributedString(string: "Row")))
		#expect(b.documentBacklinks ?? [] == [])
	}

	@Test("BL-004 Deleting an outline removes its backlinks from the outlines it linked to")
	func bl004() async throws {
		let (a, accountManager) = try await makeOutline("""
			- Row
			""")
		defer { deleteAccountManager(accountManager) }
		let b = try await addOutline("B", topic: "B row", to: accountManager)
		let c = try await addOutline("C", topic: "C row", to: accountManager)
		let row = try a.row(titled: "Row")
		update(a, row, .both(linked("B", to: try #require(b.id.url)), linked("C", to: try #require(c.id.url))))
		let cRow = try c.row(titled: "C row")
		update(c, cRow, .topic(linked("A", to: try #require(a.id.url))))
		#expect(b.documentBacklinks == [a.id])
		#expect(c.documentBacklinks == [a.id])

		let account = try #require(accountManager.localAccount)
		account.deleteDocument(try #require(a.account?.findDocument(a.id)))

		#expect(b.documentBacklinks ?? [] == [])
		#expect(c.documentBacklinks ?? [] == [])
	}

	@Test("BL-005 Duplicating an outline links the copy to the same documents and registers backlinks on them")
	func bl005() async throws {
		let (a, accountManager) = try await makeOutline("""
			- Row
			""")
		defer { deleteAccountManager(accountManager) }
		let b = try await addOutline("B", topic: "B row", to: accountManager)
		let row = try a.row(titled: "Row")
		update(a, row, .topic(linked("Row", to: try #require(b.id.url))))
		#expect(b.documentBacklinks == [a.id])

		let copy = a.duplicate(account: try #require(accountManager.localAccount))

		#expect(copy.documentLinks == [b.id])
		#expect(Set(b.documentBacklinks ?? []) == [a.id, copy.id])
		#expect(b.documentBacklinks?.count == 2)
	}

}
