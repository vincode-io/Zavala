//
//  Row.swift
//  
//
//  Created by Maurice Parker on 12/24/20.
//

import UIKit
import UniformTypeIdentifiers
import OrderedCollections
import VinMarkdown

public enum RowStrings {
	case topicMarkdown(String?)
	case noteMarkdown(String?)
	case topic(NSAttributedString?)
	case note(NSAttributedString?)
	case both(NSAttributedString?, NSAttributedString?)
}

public struct AltLinkResolvingActions: OptionSet, Sendable {
	
	public static let fixedAltLink = AltLinkResolvingActions(rawValue: 1)
	public static let foundAltLink = AltLinkResolvingActions(rawValue: 2)
	
	public let rawValue: Int
	public init(rawValue: Int) {
		self.rawValue = rawValue
	}
	
}

public final class Row: NSObject, NSCopying, RowContainer, Identifiable {
	
	public static let typeIdentifier = "io.vincode.Zavala.Row"
	
	public weak var parent: RowContainer?
	public var shadowTableIndex: Int?
	
	public var isCloudKit: Bool {
		return outline?.isCloudKit ?? false
	}
	
	public var cloudKitMetaData: Data? {
		didSet {
			outline?.rowsFile?.markAsDirty()
		}
	}
	
	public var isCloudKitMerging: Bool = false
	
	public let id: String
	
	public var isExpanded: Bool

	/// Direct storage of child rows in sorted order by their `order` property.
	public internal(set) var rows: [Row] = []

	public var isAnyParentComplete: Bool {
		if let parentRow = parent as? Row {
			return parentRow.isComplete ?? false || parentRow.isAnyParentComplete
		}
		return false
	}
	
	public weak var outline: Outline? {
		didSet {
			if let outline {
				_entityID = .row(outline.id.accountID, outline.id.documentUUID, id)
			}
		}
	}
	
	public var entityID: EntityID {
		guard let entityID = _entityID else {
			fatalError("Missing EntityID for row")
		}
		return entityID
	}
	
	/// Legacy rowOrder - only used during migration from old file format.
	/// This is populated when loading from RowCoder and used to migrate to fractional indexing.
	var migrationRowOrder: OrderedSet<String>?

	// MARK: - Fractional Indexing Properties

	/// The order value for this row within its parent, used for fractional indexing.
	/// This value determines sort order via lexicographic string comparison.
	public var order: String = "" {
		willSet {
			if isCloudKit && ancestorOrder == nil {
				ancestorOrder = order
			}
		}
	}

	/// The ID of this row's parent row. If nil, the row is a top-level row (parent is Outline).
	public var parentID: String? {
		willSet {
			if isCloudKit && ancestorParentID == nil {
				ancestorParentID = parentID
			}
		}
	}

	/// CloudKit merge support for order
	var ancestorOrder: String?
	var serverOrder: String?

	/// CloudKit merge support for parentID
	var ancestorParentID: String?
	var serverParentID: String?

	var isPartOfSearchResult = false {
		didSet {
			guard isPartOfSearchResult else { return }
			
			var parentRow = parent as? Row
			while (parentRow != nil) {
				parentRow!.isPartOfSearchResult = true
				parentRow = parentRow?.parent as? Row
			}
		}
	}
	
	private var _entityID: EntityID?
	
	public var trueLevel: Int {
		var parentCount = 0
		var parentRow = parent as? Row
		
		while parentRow != nil {
			parentCount = parentCount + 1
			parentRow = parentRow?.parent as? Row
		}
		
		return parentCount
	}
	
	public var currentLevel: Int {
		guard self != outline?.focusRow else {
			return 0
		}
		
		var parentCount = outline?.focusRow == nil ? 0 : 1
		var parentRow = parent as? Row
		
		while parentRow != nil && parentRow != outline?.focusRow {
			parentCount = parentCount + 1
			parentRow = parentRow?.parent as? Row
		}
		
		return parentCount
	}
	
	public var outlineNumbering: String? {
		switch outline?.numberingStyle {
		case .simple: return simpleNumbering
		case .decimal: return decimalNumbering
		case .legal: return legalNumbering
		default: return nil
		}
	}
	
	public var simpleNumbering: String {
		let index = parent?.firstIndexOfRow(self) ?? 0
		return String(index + 1) + "."
	}
	
	public var decimalNumbering: String {
		var result = String()
		var currentRow: Row? = self
		
		while currentRow != nil {
			let index = currentRow!.parent?.firstIndexOfRow(currentRow!) ?? 0
			result = String(index + 1) + "." + result
			currentRow = currentRow?.parent as? Row
		}
		
		return result
	}
	
	public var legalNumbering: String {
		let index = parent?.firstIndexOfRow(self) ?? 0
		return (index + 1).legalNumbering(level: trueLevel + 1)
	}
	
	public var isExpandable: Bool {
		guard rows.count > 0 else { return false }
		return !isExpanded
	}
	
	public var isCollapsable: Bool {
		guard rows.count > 0 else { return false }
		return isExpanded
	}
	
	public var isCompletable: Bool {
		return !isUncompletable
	}
	
	public var isAutoCompletable: Bool {
		guard isCompletable else { return false }
		
		var foundOneChildCompleted = false
		var foundOneChildUncompleted = false
		
		for child in rows {
			if child.isUncompletable {
				foundOneChildCompleted = true
			}
			if child.isCompletable {
				foundOneChildUncompleted = true
			}
			if foundOneChildCompleted && foundOneChildUncompleted {
				return false
			}
		}
		
		return foundOneChildCompleted
	}
	
	public var isUncompletable: Bool {
		return isComplete ?? false
	}
	
	public var isAutoUncompletable: Bool {
		guard isUncompletable else { return false }
		
		for child in rows {
			if child.isCompletable {
				return true
			}
		}
		
		return false
	}
	
	var ancestorIsComplete: Bool?
	var serverIsComplete: Bool?
	public internal(set) var isComplete: Bool? {
		willSet {
			if isCloudKit && ancestorIsComplete == nil {
				ancestorIsComplete = isComplete
			}
		}
	}
	
	public var isNoteEmpty: Bool {
		return note == nil
	}
	
	public var topic: NSAttributedString? {
		get {
			guard let topic = topicData else { return nil }
			if topicCache == nil {
				topicCache = topic.toAttributedString()
				topicCache = restoreCodeInlineAttributes(topicCache)
				topicCache = replaceImages(attrString: topicCache, isNotes: false)
			}
			return topicCache
		}
		set {
			if let attrText = newValue {
				let (cleanAttrText, newImages) = splitOffImages(attrString: attrText, isNotes: false)
				topicData = cleanAttrText.toData()
				
				var notesImages = images?.filter { $0.isInNotes ?? false } ?? [Image]()
				notesImages.append(contentsOf: newImages)
				
				if let images {
					outline?.requestCloudKitUpdates(for: images.filter({ !($0.isInNotes ?? false) }).map({ $0.id }))
				}
				outline?.requestCloudKitUpdates(for: newImages.map({ $0.id }))
				
				images = notesImages
			} else {
				topicData = nil
				images = images?.filter { $0.isInNotes ?? false }
			}
			outline?.requestCloudKitUpdate(for: entityID)
		}
	}
	
	public var note: NSAttributedString? {
		get {
			guard let note = noteData else { return nil }
			if noteCache == nil {
				noteCache = note.toAttributedString()
				noteCache = restoreCodeInlineAttributes(noteCache)
				noteCache = replaceImages(attrString: noteCache, isNotes: true)
			}
			return noteCache
		}
		set {
			if let attrText = newValue {
				let (cleanAttrText, newImages) = splitOffImages(attrString: attrText, isNotes: true)
				noteData = cleanAttrText.toData()
				
				var topicImages = images?.filter { !($0.isInNotes ?? false) } ?? [Image]()
				topicImages.append(contentsOf: newImages)
				
				if let images {
					outline?.requestCloudKitUpdates(for: images.filter({ $0.isInNotes ?? false }).map({ $0.id }))
				}
				outline?.requestCloudKitUpdates(for: newImages.map({ $0.id }))
				
				images = topicImages
			} else {
				noteData = nil
				images = images?.filter { !($0.isInNotes ?? false) }
			}
			outline?.requestCloudKitUpdate(for: entityID)
		}
	}
	
	public var rowStrings: RowStrings {
		get {
			return RowStrings.both(topic, note)
		}
		set {
			switch newValue {
			case .topicMarkdown(let topicMarkdown):
				self.topic = convertMarkdown(topicMarkdown, isInNotes: false)
			case .noteMarkdown(let noteMarkdown):
				self.note = convertMarkdown(noteMarkdown, isInNotes: true)
			case .topic(let topic):
				self.topic = topic
			case .note(let note):
				self.note = note
			case .both(let topic, let note):
				self.topic = topic
				self.note = note
			}
		}
	}
	
	public var searchResultCoordinates = NSHashTable<SearchResultCoordinates>.weakObjects()
	
	// Whether ancestorTopicData holds the value from before this device's edit. It's tracked separately because
	// that value can itself be nil, e.g. for a new row, and nil can't also mean "not captured yet".
	var hasAncestorTopicData = false
	var ancestorTopicData: Data?
	var serverTopicData: Data?
	var topicData: Data? {
		willSet {
			if isCloudKit && !hasAncestorTopicData {
				ancestorTopicData = topicData
				hasAncestorTopicData = true
			}
		}
		didSet {
			topicCache = nil
		}
	}
	
	// See hasAncestorTopicData
	var hasAncestorNoteData = false
	var ancestorNoteData: Data?
	var serverNoteData: Data?
	var noteData: Data? {
		willSet {
			if isCloudKit && !hasAncestorNoteData {
				ancestorNoteData = noteData
				hasAncestorNoteData = true
			}
		}
		didSet {
			noteCache = nil
		}
	}
	
	var images: [Image]? {
		get {
			return outline?.findImages(rowID: id)
		}
		set {
			outline?.updateImages(rowID: id, images: newValue)
			topicCache = nil
			noteCache = nil
		}
	}
	
	private static let markdownImagePattern = "!\\]\\]\\(([^)]+).png\\)"
	
	private var topicCache: NSAttributedString?
	private var noteCache: NSAttributedString?
	
	public init(outline: Outline?) {
		self.isComplete = false
		self.id = UUID().uuidString
		self.outline = outline
		if let outline {
			self._entityID = .row(outline.id.accountID, outline.id.documentUUID, id)
		}
		self.isExpanded = true
		super.init()
	}

	init(outline: Outline, id: String) {
		self.outline = outline
		self.id = id
		self._entityID = .row(outline.id.accountID, outline.id.documentUUID, id)
		self.isExpanded = true
		super.init()
	}


	public init(outline: Outline, topicMarkdown: String? = nil, noteMarkdown: String? = nil) {
		self.isComplete = false
		self.id = UUID().uuidString
		self.outline = outline
		self._entityID = .row(outline.id.accountID, outline.id.documentUUID, id)
		self.isExpanded = true
		super.init()
		self.topic = convertMarkdown(topicMarkdown, isInNotes: false)
		self.note = convertMarkdown(noteMarkdown, isInNotes: true)
	}
	
	init(coder: RowCoder) {
		self.cloudKitMetaData = coder.cloudKitMetaData
		self.id = coder.id
		self.hasAncestorTopicData = coder.hasAncestorTopicData
		self.ancestorTopicData = coder.ancestorTopicData
		self.topicData = coder.topicData
		self.hasAncestorNoteData = coder.hasAncestorNoteData
		self.ancestorNoteData = coder.ancestorNoteData
		self.noteData = coder.noteData
		self.isExpanded = coder.isExpanded
		self.ancestorIsComplete = coder.ancestorIsComplete
		self.isComplete = coder.isComplete
		// Load legacy rowOrder for migration purposes only
		self.migrationRowOrder = coder.rowOrder.isEmpty ? nil : coder.rowOrder
		// Fractional indexing properties
		self.order = coder.order
		self.parentID = coder.parentID
		self.ancestorOrder = coder.ancestorOrder
		self.ancestorParentID = coder.ancestorParentID
	}
	
	public func topicMarkdown(type: UTType, format: Bool = false, useAltLinks: Bool = false, useSidecar: Bool = false, headingLinks: [String: String] = [:]) -> String? {
		return convertAttrString(topic, isInNotes: false, type: type, format: format, useAltLinks: useAltLinks, useSidecar: useSidecar, headingLinks: headingLinks)
	}
	
	public func noteMarkdown(type: UTType, format:Bool = false, useAltLinks: Bool = false, useSidecar: Bool = false, headingLinks: [String: String] = [:]) -> String? {
		return convertAttrString(note, isInNotes: true, type: type, format: format, useAltLinks: useAltLinks, useSidecar: useSidecar, headingLinks: headingLinks)
	}
	
	public func duplicate(newOutline: Outline) -> Row {
		let row = Row(outline: newOutline)

		row.topicData = topicData
		row.noteData = noteData
		row.isExpanded = isExpanded
		row.isComplete = isComplete
		row.order = order
		row.parentID = parentID
		row.images = images?.map { $0.duplicate(outline: newOutline, accountID: newOutline.id.accountID, documentUUID: newOutline.id.documentUUID, rowUUID: row.id) }

		return row
	}
	
	public func importRow(topicMarkdown: String?, noteMarkdown: String?, images: [String: Data]?) {
		guard let regEx = try? NSRegularExpression(pattern: Self.markdownImagePattern, options: []) else {
			return
		}
		
		var matchedImages = [Image]()
		
		func importMarkdown(_ markdown: String, isInNotes: Bool) -> NSAttributedString? {
			
			#if canImport(UIKit)
			let mangledMarkdown = markdown.replacingOccurrences(of: "![", with: "!]")
			let baseFont = UIFont.preferredFont(forTextStyle: .body)
			let attrString = NSMutableAttributedString(markdownRepresentation: mangledMarkdown, attributes: [.font : baseFont])

			// Apply monospace font to code inline ranges so that the font trait survives
			// RTF serialization. The restoreCodeInlineAttributes() method will detect the
			// monospace trait and re-apply the .codeInline attribute on deserialization.
			nonisolated(unsafe) let unsafeAttrString = attrString
			attrString.enumerateAttribute(.codeInline, in: NSRange(location: 0, length: attrString.length), options: []) { value, range, _ in
				guard value != nil else { return }
				let size = baseFont.pointSize
				var monoFont = UIFont.monospacedSystemFont(ofSize: size, weight: .regular)
				if let currentFont = unsafeAttrString.attribute(.font, at: range.location, effectiveRange: nil) as? UIFont {
					let traits = currentFont.fontDescriptor.symbolicTraits
					if let descriptor = monoFont.fontDescriptor.withSymbolicTraits(traits) {
						monoFont = UIFont(descriptor: descriptor, size: size)
					}
				}
				unsafeAttrString.addAttribute(.font, value: monoFont, range: range)
			}

			let strippedString = attrString.string
			let matches = regEx.allMatches(in: strippedString)

			for match in matches {
				guard let wholeRange = Range(match.range(at: 0), in: strippedString), let captureRange = Range(match.range(at: 1), in: strippedString) else {
					continue
				}

				let currentString = attrString.string
				let wholeString = strippedString[wholeRange]
				guard let wholeStringRange = currentString.range(of: wholeString) else {
					continue
				}

				let offset = currentString[currentString.startIndex..<wholeStringRange.lowerBound].utf16.count
				attrString.replaceCharacters(in: NSRange(location: offset, length: wholeString.utf16.count), with: "")

				let imageUUID = String(strippedString[captureRange])
				if let data = images?[imageUUID] {
					let imageID = EntityID.image(entityID.accountID, entityID.documentUUID, entityID.rowUUID, imageUUID)
					matchedImages.append(Image(outline: outline!, id: imageID, isInNotes: isInNotes, offset: offset, data: data))
				}
			}

			resolveAltLinks(attrString: attrString)

			return attrString
			#endif
		}

		// We always have to process both the Topic and the Note to get the matched images right even if only
		// topicMarkdown or noteMarkdown are passed in.

		if let topicMarkdown {
			self.topic = importMarkdown(topicMarkdown, isInNotes: false)
		} else if let topicMarkdown = self.topicMarkdown(type: .md) {
			self.topic = importMarkdown(topicMarkdown, isInNotes: false)
		}

		if let noteMarkdown {
			self.note = importMarkdown(noteMarkdown, isInNotes: true)
		} else if let noteMarkdown = self.noteMarkdown(type: .md) {
			self.note = importMarkdown(noteMarkdown, isInNotes: true)
		}

		detectData()
		
		outline?.updateImages(rowID: id, images: matchedImages)
	}
	
	public func findImage(id: EntityID) -> Image? {
		return images?.first(where: { $0.id == id })
	}
	
	public func saveImage(_ image: Image) {
		var foundImages = images
		
		if foundImages == nil {
			images = [image]
		} else {
			if let index = foundImages!.firstIndex(where: { $0.id == image.id }) {
				foundImages!.remove(at: index)
			}
			foundImages!.append(image)
			images = foundImages
		}
		
		topicCache = nil
		noteCache = nil
	}
	
	public func deleteImage(id: EntityID) {
		images?.removeAll(where: { $0.id == id })
		topicCache = nil
		noteCache = nil
	}
	
	public func complete() {
		guard isCompletable else { return }
		isComplete = true
		outline?.requestCloudKitUpdate(for: entityID)
	}
	
	public func uncomplete() {
		guard isUncompletable else { return }
		isComplete = false
		outline?.requestCloudKitUpdate(for: entityID)
	}
	
	public func isDecendent(_ row: Row) -> Bool {
		if let parentRow = parent as? Row, parentRow.id == row.id || parentRow.isDecendent(row) {
			return true
		}
		return false
	}
	
	/// Returns itself or the first ancestor that shares a parent with the given row
	public func ancestorSibling(_ row: Row) -> Row? {
		guard let parent else { return nil }
		
		if parent.containsRow(row) || containsRow(row) {
			return self
		}
		
		if let parentRow = parent as? Row {
			return parentRow.ancestorSibling(row)
		}
		
		return nil
	}
	
	public func hasSameParent(_ row: Row) -> Bool {
		if let parentOutline = parent as? Outline, let rowOutline = row.parent as? Outline {
			return parentOutline.id == rowOutline.id
		}
		if let parentRow = parent as? Row, let rowRow = row.parent as? Row {
			return parentRow.id == rowRow.id
		}
		return false
	}
	
	public func markdownList(numberingStyle: Outline.NumberingStyle) -> String {
		let visitor = MarkdownListVisitor(format: false, useAltLinks: false, useSidecar: false, numberingStyle: numberingStyle)
		visit(visitor: visitor.visitor)
		return visitor.markdown
	}
	
	public func resolveAltLinks() -> AltLinkResolvingActions {
		var actionsTaken = AltLinkResolvingActions()
		
		if let topic {
			let mutableTopic = NSMutableAttributedString(attributedString: topic)
			actionsTaken.formUnion(resolveAltLinks(attrString: mutableTopic))
			self.topic = mutableTopic
		}
		
		if let note {
			let mutableNote = NSMutableAttributedString(attributedString: note)
			actionsTaken.formUnion(resolveAltLinks(attrString: mutableNote))
			self.note = mutableNote
		}
		
		return actionsTaken
	}
	
	public func detectData() {
		guard outline?.automaticallyCreateLinks ?? true else { return }
		
		if let topic = self.topic {
			let mutableTopic = NSMutableAttributedString(attributedString: topic)
			mutableTopic.detectData()
			self.topic = mutableTopic
		}
		
		if let note = self.note {
			let mutableNote = NSMutableAttributedString(attributedString: note)
			mutableNote.detectData()
			self.note = mutableNote
		}
	}
	
	public func clearSearchResults() {
		isPartOfSearchResult = false
		searchResultCoordinates = NSHashTable<SearchResultCoordinates>.weakObjects()
	}
	
	public func visit(visitor: (Row) -> Void) {
		visitor(self)
	}
	
	public override func isEqual(_ object: Any?) -> Bool {
		guard let other = object as? Self else { return false }
		if self === other { return true }
		return id == other.id
	}
	
	public override var hash: Int {
		var hasher = Hasher()
		hasher.combine(id)
		return hasher.finalize()
	}
	
	nonisolated public func copy(with zone: NSZone? = nil) -> Any {
		return self
	}
	
	func toCoder() -> RowCoder {
		return RowCoder(cloudKitMetaData: cloudKitMetaData,
						id: id,
						hasAncestorTopicData: hasAncestorTopicData,
						ancestorTopicData: ancestorTopicData,
						topicData: topicData,
						hasAncestorNoteData: hasAncestorNoteData,
						ancestorNoteData: ancestorNoteData,
						noteData: noteData,
						isExpanded: isExpanded,
						ancestorIsComplete: ancestorIsComplete,
						isComplete: isComplete,
						ancestorRowOrder: nil,
						rowOrder: [],
						order: order,
						parentID: parentID,
						ancestorOrder: ancestorOrder,
						ancestorParentID: ancestorParentID)
	}
	
}

// MARK: Helpers

private extension Row {
	
	func replaceImages(attrString: NSAttributedString?, isNotes: Bool) -> NSAttributedString? {
		guard let attrString else { return nil }
		let mutableAttrString = NSMutableAttributedString(attributedString: attrString)
		
		mutableAttrString.enumerateAttribute(.attachment, in: .init(location: 0, length: mutableAttrString.length), options: []) { (attribute, range, _) in
			mutableAttrString.removeAttribute(.attachment, range: range)
		}
		
		for image in images?.sorted(by: { $0.offset ?? 0 < $1.offset ?? 0 }) ?? [Image]() {
			if image.isInNotes == isNotes {
				insertImageAttachment(attrString: mutableAttrString, image: image, offset: image.offset ?? 0)
			}
		}

		return mutableAttrString
	}
	
	func splitOffImages(attrString: NSAttributedString, isNotes: Bool) -> (NSMutableAttributedString, [Image]) {
		guard let outline else {
			fatalError("Missing Outline")
		}
		
		let mutableAttrString = NSMutableAttributedString(attributedString: attrString)
		var images = [Image]()
		
		#if canImport(UIKit)
		var attachmentRanges = [(NSRange, ImageTextAttachment)]()
		mutableAttrString.enumerateAttribute(.attachment, in: .init(location: 0, length: mutableAttrString.length), options: []) { (value, range, _) in
			if let imageTextAttachment = value as? ImageTextAttachment {
				attachmentRanges.append((range, imageTextAttachment))
			}
		}
		
		for (range, imageTextAttachment) in attachmentRanges.reversed() {
			if let imageUUID = imageTextAttachment.imageUUID, let pngData = imageTextAttachment.image?.pngData() {
				let entityID = EntityID.image(outline.id.accountID, outline.id.documentUUID, id, imageUUID)
				
				if let image = findImage(id: entityID) {
					image.offset = range.location
					images.append(image)
				} else {
					let image = Image(outline: outline, id: entityID, isInNotes: isNotes, offset: range.location, data: pngData)
					images.append(image)
				}
			}
			mutableAttrString.replaceCharacters(in: range, with: "")
		}
		#endif
		
		return (mutableAttrString, images)
	}
	
	func convertAttrString(_ attrString: NSAttributedString?, isInNotes: Bool, type: UTType, format: Bool, useAltLinks: Bool, useSidecar: Bool, headingLinks: [String: String] = [:]) -> String? {
		guard let attrString else { return nil	}

		let result = NSMutableAttributedString(attributedString: attrString)

		// Row Links that point at a Row that is exported as a heading become links to that heading.
		// This has to run before the alt link handling so that these Row Links don't get turned into
		// links to the top of a document instead.
		if !headingLinks.isEmpty {
			result.enumerateAttribute(.link, in: .init(location: 0, length: result.length), options: []) { (value, range, _) in
				guard let url = value as? URL,
					  case .row(_, _, let rowUUID)? = EntityID(url: url),
					  let headingLink = headingLinks[rowUUID],
					  let headingURL = URL(string: headingLink) else { return }

				result.removeAttribute(.link, range: range)
				result.addAttribute(.link, value: headingURL, range: range)
			}
		}

		if useAltLinks {
			result.enumerateAttribute(.link, in: .init(location: 0, length: result.length), options: []) { (value, range, _) in
				guard let url = value as? URL,
					  let entityID = EntityID(url: url),
					  let accountManager = outline?.account?.accountManager,
					  let document = accountManager.findDocument(entityID),
					  let newURL = URL(string: document.filename(type: type)) else { return }
				
				result.removeAttribute(.link, range: range)
				result.addAttribute(.link, value: newURL, range: range)
			}
		}

		if let images = images?.filter({ $0.isInNotes == isInNotes }), !images.isEmpty, let dirName = outline?.assetDirectoryName {
			let sortedImages = images.sorted(by: { $0.offset ?? 0 > $1.offset ?? 0 })
			for image in sortedImages {
				let markdownString = if useSidecar {
					"![](\(dirName)/\(image.id.imageUUID).png)"
				} else {
					"![](\(image.id.imageUUID).png)"
				}

				let offset = image.offset ?? 0
				let attachmentRange = NSRange(location: offset, length: 1)

				// The \u{fffc} character is a placeholder character for RTF. It should always be there, but if not
				// we will insert the image markdown string anyway.
				if offset < result.length, result.attributedSubstring(from: attachmentRange).string == "\u{fffc}" {
					result.replaceCharacters(in: attachmentRange, with: NSAttributedString(string: markdownString, attributes: [.markdownLiteral: true]))
				} else {
					result.insert(NSAttributedString(string: markdownString, attributes: [.markdownLiteral: true]), at: offset)
				}
			}
		}

		// The image Markdown is marked as literal so that it isn't escaped along with the rest of the text.
		let markdown = result.markdownRepresentation

		if format {
			return wrapMarkdownLines(markdown)
		} else {
			return markdown
		}
	}
	
	func wrapMarkdownLines(_ markdown: String, maxLength: Int = 79) -> String {
		let existingLines = markdown.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
		var wrappedLines = [String]()
		
		for line in existingLines {
			if line.count <= maxLength {
				wrappedLines.append(line)
				continue
			}
			
			let tokens = tokenizeMarkdownLine(line)
			var currentLine = ""
			
			for token in tokens {
				if currentLine.isEmpty {
					currentLine = token
				} else if currentLine.count + 1 + token.count <= maxLength {
					currentLine += " " + token
				} else {
					wrappedLines.append(currentLine)
					currentLine = token
				}
			}
			
			if !currentLine.isEmpty {
				wrappedLines.append(currentLine)
			}
		}
		
		return wrappedLines.joined(separator: "\n")
	}
	
	/// Splits a markdown line into tokens that should not be broken
	/// apart. Markdown links and images are kept as single tokens.
	func tokenizeMarkdownLine(_ line: String) -> [String] {
		var tokens = [String]()
		var remaining = line[line.startIndex...]
		
		// Pattern matches ![alt](url) and [text](url)
		let linkPattern = /!?\[[^\]]*\]\([^)]*\)/
		
		while let match = remaining.firstMatch(of: linkPattern) {
			// Add any text before the match as individual word tokens
			let before = remaining[remaining.startIndex..<match.range.lowerBound]
			if !before.isEmpty {
				let words = before.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
				tokens.append(contentsOf: words)
			}
			
			// Add the entire link/image as a single token
			tokens.append(String(match.output))
			remaining = remaining[match.range.upperBound...]
		}
		
		// Add any remaining text after the last match
		if !remaining.isEmpty {
			let words = remaining.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
			tokens.append(contentsOf: words)
		}
		
		return tokens
	}
	
	func convertMarkdown(_ markdown: String?, isInNotes: Bool) -> NSAttributedString? {
		guard let markdown, let regEx = try? NSRegularExpression(pattern: Self.markdownImagePattern, options: []) else {
			return nil
		}

		#if canImport(UIKit)
		let mangledMarkdown = markdown.replacingOccurrences(of: "![", with: "!]")
		let baseFont = UIFont.preferredFont(forTextStyle: .body)
		let result = NSMutableAttributedString(markdownRepresentation: mangledMarkdown, attributes: [.font : baseFont])
		
		// Apply monospace font to code inline ranges so that the font trait survives
		// RTF serialization. The restoreCodeInlineAttributes() method will detect the
		// monospace trait and re-apply the .codeInline attribute on deserialization.
		result.enumerateAttribute(.codeInline, in: NSRange(location: 0, length: result.length), options: []) { value, range, _ in
			guard value != nil else { return }
			let size = baseFont.pointSize
			var monoFont = UIFont.monospacedSystemFont(ofSize: size, weight: .regular)
			if let currentFont = result.attribute(.font, at: range.location, effectiveRange: nil) as? UIFont {
				let traits = currentFont.fontDescriptor.symbolicTraits
				if let descriptor = monoFont.fontDescriptor.withSymbolicTraits(traits) {
					monoFont = UIFont(descriptor: descriptor, size: size)
				}
			}
			result.addAttribute(.font, value: monoFont, range: range)
		}
		
		let strippedString = result.string
		let matches = regEx.allMatches(in: strippedString)
		
		for match in matches {
			guard let wholeRange = Range(match.range(at: 0), in: strippedString), let captureRange = Range(match.range(at: 1), in: strippedString) else {
				continue
			}
			
			let currentString = result.string
			let wholeString = strippedString[wholeRange]
			guard let wholeStringRange = currentString.range(of: wholeString) else {
				continue
			}
			
			let offset = currentString[currentString.startIndex..<wholeStringRange.lowerBound].utf16.count
			result.replaceCharacters(in: NSRange(location: offset, length: wholeString.utf16.count), with: "")

			let imageUUID = String(strippedString[captureRange])
			let imageID = EntityID.image(entityID.accountID, entityID.documentUUID, entityID.rowUUID, imageUUID)
			if let image = findImage(id: imageID) {
				insertImageAttachment(attrString: result, image: image, offset: offset)
			}
		}
		
		resolveAltLinks(attrString: result)

		return result
		#else
		return nil
		#endif
	}
	
	func insertImageAttachment(attrString: NSMutableAttributedString, image: Image, offset: Int) {
		#if canImport(UIKit)
		let attachment = ImageTextAttachment(data: image.data, ofType: UTType.png.identifier)
		attachment.imageUUID = image.id.imageUUID
		let imageAttrText = NSAttributedString(attachment: attachment)
		
		// Even though this should never happen, I have seen it. Let's just make sure we don't crash and recover best we can.
		if offset <= attrString.length {
			attrString.insert(imageAttrText, at: offset)
		} else {
			attrString.insert(imageAttrText, at: attrString.length)
		}
		#endif
	}

	// This hack really sucks, but since RTF doesn't encode custom attributes, we don't have much choice. Should have persisted
	// using Markdown.
	func restoreCodeInlineAttributes(_ attrString: NSAttributedString?) -> NSAttributedString? {
		#if canImport(UIKit)
		guard let attrString, attrString.length > 0 else { return attrString }
		
		let mutable = NSMutableAttributedString(attributedString: attrString)
		
		mutable.enumerateAttribute(.font, in: NSRange(location: 0, length: mutable.length), options: []) { value, range, _ in
			guard let font = value as? UIFont else { return }
			let monoFont = UIFont.monospacedSystemFont(ofSize: UIFont.systemFontSize, weight: .regular)
			guard font.fontName == monoFont.fontName else { return }
			if font.fontDescriptor.symbolicTraits.contains(.traitMonoSpace) {
				mutable.addAttribute(.codeInline, value: true, range: range)
			}
		}
		
		return mutable
		#else
		return attrString
		#endif
	}
	
	@discardableResult
	func resolveAltLinks(attrString: NSMutableAttributedString) -> AltLinkResolvingActions {
		var actionsTaken = AltLinkResolvingActions()
		
		attrString.enumerateAttribute(.link, in: .init(location: 0, length: attrString.length), options: []) { (value, range, _) in
			guard let url = value as? URL, url.scheme == nil else { return }

			if let documentURL = outline?.account?.findDocument(filename: url.path)?.id.url {
				attrString.removeAttribute(.link, range: range)
				attrString.addAttribute(.link, value: documentURL, range: range)
				actionsTaken.insert(.fixedAltLink)
			} else {
				outline?.hasAltLinks = true
				actionsTaken.insert(.foundAltLink)
			}
		}
		
		return actionsTaken
	}
	
}
