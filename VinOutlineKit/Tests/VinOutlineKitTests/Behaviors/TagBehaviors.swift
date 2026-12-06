//
//  TagBehaviors.swift
//  VinOutlineKitTests
//
//  TG-001..010: the account's tags: names, nesting, which documents a tag shows, rename, and delete.
//  (The tags field inside an outline is ED-290..296.)
//  Sentences live in planning/behaviors/BEHAVIORS.md.
//

import Foundation
import Testing
@testable import VinOutlineKit

@Suite("Tags")
final class TagBehaviors: VOKTestCase {

	/// A fresh account. The caller deletes the account manager.
	private func makeAccount() throws -> (Account, AccountManager) {
		let accountManager = buildAccountManager()
		return (try #require(accountManager.localAccount), accountManager)
	}

	/// The names of the account's tags, in the order the sidebar lists them.
	private func names(_ account: Account) -> [String] {
		(account.tags ?? []).map(\.name)
	}

	@discardableResult
	private func makeOutline(_ title: String, tags: [String], in account: Account) throws -> Outline {
		let document = account.createOutline(title: title, tags: tags.map { account.createTag(name: $0) })
		return try #require(document.outline)
	}

	private func titles(_ documents: [Document]) -> [String] {
		documents.compactMap { $0.outline?.title }.sorted()
	}

	private func tag(_ name: String, in account: Account) throws -> VinOutlineKit.Tag {
		try #require(account.findTag(name: name))
	}

	@Test("TG-001 Tag names are trimmed around every slash and empty parts are dropped")
	func tg001() throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }

		let created = account.createTag(name: "  a / b/ ")
		#expect(created.name == "a/b")
		#expect(names(account) == ["a", "a/b"])

		#expect(account.createTag(name: "//c///d  /").name == "c/d")
		#expect(names(account) == ["a", "a/b", "c", "c/d"])
	}

	@Test("TG-002 Creating a tag that already exists gives back the existing one, and tags are listed alphabetically ignoring case")
	func tg002() throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }

		let first = account.createTag(name: "work")
		let again = account.createTag(name: " work ")
		#expect(first.id == again.id)
		#expect(names(account) == ["work"])

		account.createTag(name: "Banana")
		account.createTag(name: "apple")
		account.createTag(name: "cherry")
		#expect(names(account) == ["apple", "Banana", "cherry", "work"])
	}

	@Test("TG-003 A tag with a slash is nested under its parent, and creating a/b/c also creates a and a/b")
	func tg003() throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }

		let deep = account.createTag(name: "a/b/c")
		#expect(names(account) == ["a", "a/b", "a/b/c"])
		#expect((deep.level, deep.partialName, deep.parentName) == (2, "c", "a/b"))

		let top = TagDocuments(account: account, tag: try tag("a", in: account))
		#expect(top.children.compactMap { $0.name } == ["a/b"])
		let middle = TagDocuments(account: account, tag: try tag("a/b", in: account))
		#expect(middle.children.compactMap { $0.name } == ["a/b/c"])
		#expect(TagDocuments(account: account, tag: deep).ancestors.compactMap { $0.name } == ["a/b", "a"])
	}

	@Test("TG-004 A tag's documents include the documents of its sub-tags, and selecting several tags shows only documents that have all of them")
	func tg004() throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }
		try makeOutline("Plain a", tags: ["a"], in: account)
		try makeOutline("Deep a", tags: ["a/b"], in: account)
		try makeOutline("A and c", tags: ["a/x", "c"], in: account)
		try makeOutline("Only c", tags: ["c"], in: account)
		try makeOutline("Untagged", tags: [], in: account)

		let a = TagDocuments(account: account, tag: try tag("a", in: account))
		let ab = TagDocuments(account: account, tag: try tag("a/b", in: account))
		let c = TagDocuments(account: account, tag: try tag("c", in: account))
		#expect(titles(a.documents) == ["A and c", "Deep a", "Plain a"])
		#expect(a.itemCount == 3)
		#expect(titles(ab.documents) == ["Deep a"])
		#expect(titles(c.documents) == ["A and c", "Only c"])

		#expect(titles(TagsDocuments(containers: [a, c]).documents) == ["A and c"])
		#expect(titles(TagsDocuments(containers: [a]).documents) == ["A and c", "Deep a", "Plain a"])
		#expect(titles(TagsDocuments(containers: [ab, c]).documents) == [])
	}

	/// The names of the tags on an outline.
	private func tagNames(_ outline: Outline) -> [String] {
		outline.tags.map(\.name).sorted()
	}

	@Test("TG-005 Renaming a tag renames its sub-tags to match; renaming to a name that exists fails and changes nothing")
	func tg005() throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }
		let outline = try makeOutline("Doc", tags: ["a/b/c", "x"], in: account)

		try account.renameTag(try tag("a", in: account), to: " z ")
		#expect(names(account) == ["x", "z", "z/b", "z/b/c"])
		#expect(tagNames(outline) == ["x", "z/b/c"], "The document keeps its tags under their new names.")

		#expect(throws: AccountError.renameTagNameExistsError) {
			try account.renameTag(try tag("z/b", in: account), to: "x")
		}
		#expect(names(account) == ["x", "z", "z/b", "z/b/c"])
		#expect(tagNames(outline) == ["x", "z/b/c"])
	}

	@Test("TG-006 Renaming a nested tag under a different parent creates the new parent levels and removes the old ones if nothing else uses them")
	func tg006() throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }
		try makeOutline("Doc", tags: ["a/b", "k/m"], in: account)

		try account.renameTag(try tag("a/b", in: account), to: "x/y")
		#expect(names(account) == ["k", "k/m", "x", "x/y"], "a was only a parent level, so it is gone.")

		try account.renameTag(try tag("k/m", in: account), to: "x/m")
		#expect(names(account) == ["x", "x/m", "x/y"], "k was only a parent level, and x already existed.")
	}

	@Test("TG-007 Deleting a tag from a document keeps it while any other document uses it, and removes it and its unused parent levels when none does")
	func tg007() throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }
		let one = try makeOutline("One", tags: ["a/b"], in: account)
		let two = try makeOutline("Two", tags: ["a/b", "a/c"], in: account)
		let target = try tag("a/b", in: account)

		one.deleteTag(target)
		account.deleteTag(target)
		#expect(names(account) == ["a", "a/b", "a/c"], "Two still uses a/b.")
		#expect(tagNames(one) == [])

		two.deleteTag(target)
		account.deleteTag(target)
		#expect(names(account) == ["a", "a/c"], "a stays because a/c is under it.")

		two.deleteTag(try tag("a/c", in: account))
		account.deleteTag(try tag("a/c", in: account))
		#expect(names(account) == [], "With nothing under it and no document using it, a goes too.")
	}

	@Test("TG-008 Delete Tag removes the tag and its sub-tags from every document")
	func tg008() throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }
		let one = try makeOutline("One", tags: ["a/b", "keep"], in: account)
		let two = try makeOutline("Two", tags: ["a", "a/b/c"], in: account)

		let removed = [try tag("a", in: account), try tag("a/b", in: account), try tag("a/b/c", in: account)]

		account.forceDeleteTag(try tag("a", in: account))

		#expect(names(account) == ["keep"])
		#expect(tagNames(one) == ["keep"])
		#expect(tagNames(two) == [])
		// The documents no longer refer to the removed tags at all, not just to tags that can't be found.
		#expect(one.tagCount == 1)
		#expect(two.tagCount == 0)
		#expect(removed.allSatisfy { !one.hasTag($0) && !two.hasTag($0) })
	}

	@Test("TG-009 A document gets a tag only once")
	func tg009() throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }
		let outline = try makeOutline("Doc", tags: ["work"], in: account)

		outline.createTag(account.createTag(name: "work"))
		outline.createTag(account.createTag(name: " work/ "))

		#expect(tagNames(outline) == ["work"])
		#expect(outline.tagCount == 1)
	}

	@Test("TG-010 A new outline or an import gets the tags it is given")
	func tg010() async throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }
		let tags = [account.createTag(name: "work/plans"), account.createTag(name: "urgent")]

		let created = try #require(account.createOutline(title: "New", tags: tags).outline)
		#expect(tagNames(created) == ["urgent", "work/plans"])

		let opml = Data("<?xml version=\"1.0\"?><opml version=\"2.0\"><head><title>Imported</title></head><body><outline text=\"Row\"/></body></opml>".utf8)
		let imported = try #require(try await account.importOPML(opml, tags: tags).outline)
		#expect(tagNames(imported) == ["urgent", "work/plans"])

		let markdown = Data("# Heading\n\n* item\n".utf8)
		let defaults = Outline.Defaults(ownerName: nil, ownerEmail: nil, ownerURL: nil, numberingStyle: .none, automaticallyCreateLinks: true,
										automaticallyChangeLinkTitles: true, checkSpellingWhileTyping: true, correctSpellingAutomatically: true)
		let fromMarkdown = try #require(try await account.importMarkdown(markdown, defaults: defaults, tags: tags).outline)
		#expect(tagNames(fromMarkdown) == ["urgent", "work/plans"])
	}

	@Test("TG-012 Tag names are case-sensitive: Work and work are two tags, both listed")
	func tg012() throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }

		let lower = account.createTag(name: "work")
		let upper = account.createTag(name: "Work")

		#expect(lower.id != upper.id)
		#expect(Set(names(account)) == ["work", "Work"])
		#expect(names(account).count == 2)
	}

	@Test("TG-013 A tag name with nothing left after trimming doesn't become a tag, whether it is created or a tag is renamed to it")
	func tg013() throws {
		let (account, accountManager) = try makeAccount()
		defer { deleteAccountManager(accountManager) }
		account.createTag(name: "work")
		#expect(names(account) == ["work"])

		account.createTag(name: " / ")
		withKnownIssue("ZB-022 A name that is empty after trimming creates a tag with an empty name") {
			#expect(names(account) == ["work"])
		}

		// Clear the empty tag the line above made, so the rename below is checked on its own.
		if let empty = account.findTag(name: "") { account.forceDeleteTag(empty) }

		try? account.renameTag(try tag("work", in: account), to: "  /  ")
		withKnownIssue("ZB-022 Renaming a tag to a name that is empty after trimming gives it an empty name") {
			#expect(names(account) == ["work"])
		}
	}

}
