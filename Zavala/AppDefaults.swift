//
//  AppDefaults.swift
//  Zavala
//
//  Created by Maurice Parker on 11/10/20.
//

import UIKit
import VinOutlineKit

enum UserInterfaceColorPalette: Int, CustomStringConvertible, CaseIterable {
	case automatic = 0
	case light = 1
	case dark = 2

	var description: String {
		switch self {
		case .automatic:
			return .automaticControlLabel
		case .light:
			return .lightControlLabel
		case .dark:
			return .darkControlLabel
		}
	}
	
}

enum CreateRows: Int, CustomStringConvertible, CaseIterable {
	case indentedWithChildren = 0
	case atSameLevel = 1

	var description: String {
		switch self {
		case .indentedWithChildren:
			return .indentedWithChildrenControlLabel
		case .atSameLevel:
			return .atSameLevelControlLabel
		}
	}
}

enum EditorMaxWidth: Int, CustomStringConvertible, CaseIterable {
	case normal = 0
	case wide = 1
	case fullWidth = 2
	
	var points: CGFloat? {
		switch self {
		case .normal:
			return UIFontMetrics(forTextStyle: .body).scaledValue(for: 700)
		case .wide:
			return UIFontMetrics(forTextStyle: .body).scaledValue(for: 900)
		case .fullWidth:
			return nil
		}
	}
	
	var description: String {
		switch self {
		case .normal:
			return .normalControlLabel
		case .wide:
			return .wideControlLabel
		case .fullWidth:
			return .fullWidthControlLabel
		}
	}
}

enum ScrollMode: Int, CustomStringConvertible, CaseIterable {
	case normal = 0
	case typewriterCenter = 1
	
	var description: String {
		switch self {
		case .normal:
			return .normalControlLabel
		case .typewriterCenter:
			return .typewriterCenterControlLabel
		}
	}
}

enum DefaultsSize: Int, CustomStringConvertible, CaseIterable {
	case small = 0
	case medium = 1
	case large = 2
	
	var description: String {
		switch self {
		case .small:
			return .smallControlLabel
		case .medium:
			return .mediumControlLabel
		case .large:
			return .largeControlLabel
		}
	}
}

public extension Notification.Name {
	static let ShortcutsMenuEntriesDidChange = Notification.Name(rawValue: "ShortcutsMenuEntriesDidChange")
}

final class AppDefaults {

	nonisolated(unsafe) static let shared = AppDefaults()
	private init() {}
	
	nonisolated(unsafe) private static let store: UserDefaults = {
		if TestHost.isActive {
			UserDefaults().removePersistentDomain(forName: TestHost.defaultsSuiteName)
			return UserDefaults(suiteName: TestHost.defaultsSuiteName)!
		}
		let appIdentifierPrefix = Bundle.main.object(forInfoDictionaryKey: "AppIdentifierPrefix") as! String
		let suiteName = "\(appIdentifierPrefix)group.\(Bundle.main.bundleIdentifier!)"
		return UserDefaults.init(suiteName: suiteName)!
	}()
	
	struct Key {
		static let lastSelectedAccountID = "lastSelectedAccountID"
		static let enableMainWindowAsDefault = "enableMainWindowAsDefault"
		static let disableEditorAnimations = "disableEditorAnimations"
		static let enableLocalAccount = "enableLocalAccount"
		static let enableCloudKit = "enableCloudKit"
		static let ownerName = "ownerName"
		static let ownerEmail = "ownerEmail"
		static let ownerURL = "ownerURL"
		static let automaticallyCreateLinks = "automaticallyCreateLinks"
		static let automaticallyChangeLinkTitles = "autoLinking"
		static let numberingStyle = "numberingStyle"
		static let checkSpellingWhileTyping = "checkSpellingWhileTyping"
		static let correctSpellingAutomatically = "correctSpellingAutomatically"
		static let lastMainWindowWasClosed = "lastMainWindowWasClosed"
		static let lastNoteReindexVersion = "lastNoteReindexVersion"
		static let lastIndexedFolders = "lastIndexedFolders"
		static let openQuicklyDocumentContainerID = "openQuicklyDocumentContainerID"
		static let userInterfaceColorPalette = "userInterfaceColorPalette";
		static let createRows = "createRows";
		static let editorMaxWidth = "editorWidth";
		static let scrollMode = "scrollMode";
		static let rowIndentSize = "rowIndentSize"
		static let rowSpacingSize = "rowSpacingSize"
		static let textZoom = "textZoom"
		static let outlineFonts = "outlineFonts"
		static let documentHistory = "documentHistory"
		static let confirmDeleteCompletedRows = "confirmDeleteCompletedRows"
		static let shortcutsMenuEntries = "shortcutsMenu"
		static let showShortcutsMenu = "showShortcutsMenu"
		static let upgradedDefaultsToV2 = "upgradedDefaultsToV2"
		static let upgradedDefaultsToV2dot3 = "upgradedDefaultsToV2dot3"
		static let upgradedDefaultsToV3dot1 = "upgradedDefaultsToV3dot1"
		static let upgradedDefaultsToV3dot2 = "upgradedDefaultsToV3dot2"
		static let lastReviewPromptDate = "lastReviewPromptDate"
		static let lastReviewPromptAppVersion = "lastReviewPromptAppVersion"
	}
	
	/// Settings that sync between devices (the outline defaults, the owner fields, the shortcuts menu) live in the
	/// iCloud key-value store. A test host keeps them in its own throwaway defaults instead: the store does nothing
	/// without the iCloud entitlement, and with it a test would change the developer's real settings.
	static var syncedStore: any SyncedKeyValueStore {
		TestHost.isActive ? store : NSUbiquitousKeyValueStore.default
	}

	let isDeveloperBuild: Bool = {
		if let dev = Bundle.main.object(forInfoDictionaryKey: "DeveloperEntitlements") as? String, dev == "-dev" {
			return true
		}
		return false
	}()

	var lastSelectedAccountID: Int {
		get {
			return Self.int(for: Key.lastSelectedAccountID)
		}
		set {
			Self.setInt(for: Key.lastSelectedAccountID, newValue)
		}
	}
	
	var enableMainWindowAsDefault: Bool {
		get {
			return Self.bool(for: Key.enableMainWindowAsDefault)
		}
		set {
			Self.setBool(for: Key.enableMainWindowAsDefault, newValue)
		}
	}
	
	var disableEditorAnimations: Bool {
		get {
			return Self.bool(for: Key.disableEditorAnimations)
		}
		set {
			Self.setBool(for: Key.disableEditorAnimations, newValue)
		}
	}
	
	var enableLocalAccount: Bool {
		get {
			return Self.bool(for: Key.enableLocalAccount)
		}
		set {
			Self.setBool(for: Key.enableLocalAccount, newValue)
		}
	}
	
	var enableCloudKit: Bool {
		get {
			return Self.bool(for: Key.enableCloudKit)
		}
		set {
			Self.setBool(for: Key.enableCloudKit, newValue)
		}
	}

	var ownerName: String? {
		get {
			AppDefaults.syncedStore.string(forKey: Key.ownerName)
		}
		set {
			AppDefaults.syncedStore.set(newValue, forKey: Key.ownerName)
		}
	}

	var ownerEmail: String? {
		get {
			AppDefaults.syncedStore.string(forKey: Key.ownerEmail)
		}
		set {
			AppDefaults.syncedStore.set(newValue, forKey: Key.ownerEmail)
		}
	}
	
	var ownerURL: String? {
		get {
			AppDefaults.syncedStore.string(forKey: Key.ownerURL)
		}
		set {
			AppDefaults.syncedStore.set(newValue, forKey: Key.ownerURL)
		}
	}
	
	var lastMainWindowWasClosed: Bool {
		get {
			return Self.bool(for: Key.lastMainWindowWasClosed)
		}
		set {
			Self.setBool(for: Key.lastMainWindowWasClosed, newValue)
		}
	}

	/// The app version that last reindexed every Outline so that each one's Spotlight item has its note for Siri.
	var lastNoteReindexVersion: String? {
		get {
			return Self.string(for: Key.lastNoteReindexVersion)
		}
		set {
			Self.setString(for: Key.lastNoteReindexVersion, newValue)
		}
	}

	/// The folders last indexed for Siri, so that the folder index is only updated when the Tags change.
	var lastIndexedFolders: [String] {
		get {
			return AppDefaults.store.stringArray(forKey: Key.lastIndexedFolders) ?? []
		}
		set {
			AppDefaults.store.set(newValue, forKey: Key.lastIndexedFolders)
		}
	}
	
	var automaticallyChangeLinkTitles: Bool {
		get {
			return AppDefaults.syncedStore.bool(forKey: Key.automaticallyChangeLinkTitles)
		}
		set {
			AppDefaults.syncedStore.set(newValue, forKey: Key.automaticallyChangeLinkTitles)
		}
	}
	
	var automaticallyCreateLinks: Bool {
		get {
			return AppDefaults.syncedStore.bool(forKey: Key.automaticallyCreateLinks)
		}
		set {
			AppDefaults.syncedStore.set(newValue, forKey: Key.automaticallyCreateLinks)
		}
	}
	
	var numberingStyle: Outline.NumberingStyle {
		get {
			guard let numberingStyleRawValue = AppDefaults.syncedStore.string(forKey: Key.numberingStyle) else {
				return Outline.NumberingStyle.none
			}
			return Outline.NumberingStyle(rawValue: numberingStyleRawValue) ?? .none
		}
		set {
			AppDefaults.syncedStore.set(newValue.rawValue, forKey: Key.numberingStyle)
		}
	}
		
	var checkSpellingWhileTyping: Bool {
		get {
			return AppDefaults.syncedStore.bool(forKey: Key.checkSpellingWhileTyping)
		}
		set {
			AppDefaults.syncedStore.set(newValue, forKey: Key.checkSpellingWhileTyping)
		}
	}
	
	var correctSpellingAutomatically: Bool {
		get {
			return AppDefaults.syncedStore.bool(forKey: Key.correctSpellingAutomatically)
		}
		set {
			AppDefaults.syncedStore.set(newValue, forKey: Key.correctSpellingAutomatically)
		}
	}
	
	var openQuicklyDocumentContainerID: [AnyHashable : AnyHashable]? {
		get {
			return AppDefaults.store.object(forKey: Key.openQuicklyDocumentContainerID) as? [AnyHashable : AnyHashable]
		}
		set {
			AppDefaults.store.set(newValue, forKey: Key.openQuicklyDocumentContainerID)
		}
	}

	var userInterfaceColorPalette: UserInterfaceColorPalette {
		get {
			if let result = UserInterfaceColorPalette(rawValue: Self.int(for: Key.userInterfaceColorPalette)) {
				return result
			}
			return .automatic
		}
		set {
			Self.setInt(for: Key.userInterfaceColorPalette, newValue.rawValue)
		}
	}
	
	var createRows: CreateRows {
		get {
			if let result = CreateRows(rawValue: Self.int(for: Key.createRows)) {
				return result
			}
			return .indentedWithChildren
		}
		set {
			Self.setInt(for: Key.createRows, newValue.rawValue)
		}
	}

	var editorMaxWidth: EditorMaxWidth {
		get {
			if let result = EditorMaxWidth(rawValue: Self.int(for: Key.editorMaxWidth)) {
				return result
			}
			return .normal
		}
		set {
			Self.setInt(for: Key.editorMaxWidth, newValue.rawValue)
		}
	}
	
	var scrollMode: ScrollMode {
		get {
			if let result = ScrollMode(rawValue: Self.int(for: Key.scrollMode)) {
				return result
			}
			return .normal
		}
		set {
			Self.setInt(for: Key.scrollMode, newValue.rawValue)
		}
	}
	
	var rowIndentSize: DefaultsSize {
		get {
			return Self.defaultsSize(for: Key.rowIndentSize)
		}
		set {
			Self.setDefaultsSize(for: Key.rowIndentSize, newValue)
		}
	}
	
	var rowSpacingSize: DefaultsSize {
		get {
			return Self.defaultsSize(for: Key.rowSpacingSize)
		}
		set {
			Self.setDefaultsSize(for: Key.rowSpacingSize, newValue)
		}
	}
	
	var textZoom: Int {
		get {
			return Self.int(for: Key.textZoom)
		}
		set {
			Self.setInt(for: Key.textZoom, newValue)
		}
	}
	
	var outlineFonts: OutlineFontDefaults? {
		get {
			if let userInfo = AppDefaults.store.object(forKey: Key.outlineFonts) as? [String: [AnyHashable: AnyHashable]] {
				return OutlineFontDefaults(userInfo: userInfo)
			}
			return nil
		}
		set {
			AppDefaults.store.set(newValue?.userInfo, forKey: Key.outlineFonts)
		}
	}

	var documentHistory: [[AnyHashable: AnyHashable]]? {
		get {
			return AppDefaults.store.object(forKey: Key.documentHistory) as? [[AnyHashable: AnyHashable]]
		}
		set {
			AppDefaults.store.set(newValue, forKey: Key.documentHistory)
		}
	}
	
	var confirmDeleteCompletedRows: Bool {
		get {
			return Self.bool(for: Key.confirmDeleteCompletedRows)
		}
		set {
			Self.setBool(for: Key.confirmDeleteCompletedRows, newValue)
		}
	}

	var shortcutsMenuEntries: [String] {
		get {
			return AppDefaults.syncedStore.object(forKey: Key.shortcutsMenuEntries) as? [String] ?? []
		}
		set {
			AppDefaults.syncedStore.set(newValue, forKey: Key.shortcutsMenuEntries)
		}
	}

	var showShortcutsMenu: Bool {
		get {
			return Self.bool(for: Key.showShortcutsMenu)
		}
		set {
			Self.setBool(for: Key.showShortcutsMenu, newValue)
		}
	}

	var upgradedDefaultsToV2: Bool {
		get {
			return Self.bool(for: Key.upgradedDefaultsToV2)
		}
		set {
			Self.setBool(for: Key.upgradedDefaultsToV2, newValue)
		}
	}

	var upgradedDefaultsToV2dot3: Bool {
		get {
			return Self.bool(for: Key.upgradedDefaultsToV2dot3)
		}
		set {
			Self.setBool(for: Key.upgradedDefaultsToV2dot3, newValue)
		}
	}

	var upgradedDefaultsToV3dot1: Bool {
		get {
			return Self.bool(for: Key.upgradedDefaultsToV3dot1)
		}
		set {
			Self.setBool(for: Key.upgradedDefaultsToV3dot1, newValue)
		}
	}

	var upgradedDefaultsToV3dot2: Bool {
		get {
			return Self.bool(for: Key.upgradedDefaultsToV3dot2)
		}
		set {
			Self.setBool(for: Key.upgradedDefaultsToV3dot2, newValue)
		}
	}

	var lastReviewPromptDate: Date? {
		get {
			Self.date(for: Key.lastReviewPromptDate)
		}
		set {
			Self.setDate(for: Key.lastReviewPromptDate, newValue)
		}
	}

	var lastReviewPromptAppVersion: String? {
		get {
			Self.string(for: Key.lastReviewPromptAppVersion)
		}
		set {
			Self.setString(for: Key.lastReviewPromptAppVersion, newValue)
		}
	}

	var outlineDefaults: Outline.Defaults {
		return Outline.Defaults(ownerName: ownerName,
								ownerEmail: ownerEmail,
								ownerURL: ownerURL,
								numberingStyle: numberingStyle,
								automaticallyCreateLinks: automaticallyCreateLinks,
								automaticallyChangeLinkTitles: automaticallyChangeLinkTitles,
								checkSpellingWhileTyping: checkSpellingWhileTyping,
								correctSpellingAutomatically: correctSpellingAutomatically)
	}

	static func registerDefaults() {
		var defaults: [String: Any] = [Key.enableLocalAccount: true]
		
		defaults[Key.userInterfaceColorPalette] = UserInterfaceColorPalette.automatic.rawValue
		defaults[Key.outlineFonts] = OutlineFontDefaults.defaults.userInfo
		defaults[Key.confirmDeleteCompletedRows] = true
		defaults[Key.rowIndentSize] = DefaultsSize.medium.rawValue
		defaults[Key.rowSpacingSize] = DefaultsSize.medium.rawValue
		
		AppDefaults.store.register(defaults: defaults)
		
		upgradeDefaultsToV2()
		upgradeDefaultsToV2dot3()
		upgradeDefaultsToV3dot1()
		upgradeDefaultsToV3dot2()
	}

}

// MARK: Helpers

private extension AppDefaults {

	static func string(for key: String) -> String? {
		return AppDefaults.store.string(forKey: key)
	}
	
	static func setString(for key: String, _ value: String?) {
		AppDefaults.store.set(value, forKey: key)
	}

	static func bool(for key: String) -> Bool {
		return AppDefaults.store.bool(forKey: key)
	}

	static func setBool(for key: String, _ flag: Bool) {
		AppDefaults.store.set(flag, forKey: key)
	}

	static func int(for key: String) -> Int {
		return AppDefaults.store.integer(forKey: key)
	}
	
	static func setInt(for key: String, _ x: Int) {
		AppDefaults.store.set(x, forKey: key)
	}
	
	static func date(for key: String) -> Date? {
		return AppDefaults.store.object(forKey: key) as? Date
	}

	static func setDate(for key: String, _ date: Date?) {
		AppDefaults.store.set(date, forKey: key)
	}
	
	static func data(for key: String) -> Data? {
		return AppDefaults.store.object(forKey: key) as? Data
	}

	static func setData(for key: String, _ data: Data?) {
		AppDefaults.store.set(data, forKey: key)
	}
	
	static func defaultsSize(for key: String) -> DefaultsSize {
		let intValue = int(for: key)
		return DefaultsSize(rawValue: intValue)!
	}
	
	static func setDefaultsSize(for key: String, _ size: DefaultsSize) {
		setInt(for: key, size.rawValue)
	}
	
	static func upgradeDefaultsToV2() {
		guard !Self.shared.upgradedDefaultsToV2, var outlineFonts = Self.shared.outlineFonts else { return }
		
		if outlineFonts.rowFontConfigs[.tags] == OutlineFontDefaults.tagConfigV1 {
			outlineFonts.rowFontConfigs[.tags] = OutlineFontDefaults.tagConfigV2
		}
		
		Self.shared.outlineFonts = outlineFonts
		Self.shared.upgradedDefaultsToV2 = true
	}

	static func upgradeDefaultsToV2dot3() {
		guard !Self.shared.upgradedDefaultsToV2dot3 else { return }
		
		AppDefaults.shared.checkSpellingWhileTyping = true
		AppDefaults.shared.correctSpellingAutomatically = true

		if let userInfo = AppDefaults.store.object(forKey: Key.outlineFonts) as? [String: [AnyHashable: AnyHashable]] {
			let updatedUserInfo = OutlineFontDefaults.addSecondaryColorFields(userInfo: userInfo)
			AppDefaults.store.set(updatedUserInfo, forKey: Key.outlineFonts)
		}

		Self.shared.upgradedDefaultsToV2dot3 = true
	}
	
	static func upgradeDefaultsToV3dot1() {
		guard !Self.shared.upgradedDefaultsToV3dot1 else { return }
		
		AppDefaults.shared.automaticallyCreateLinks = true
		
		Self.shared.upgradedDefaultsToV3dot1 = true
	}
	
	static func upgradeDefaultsToV3dot2() {
		guard !Self.shared.upgradedDefaultsToV3dot2 else { return }
		
		if let userInfo = AppDefaults.store.object(forKey: Key.outlineFonts) as? [String: [AnyHashable: AnyHashable]] {
			let updatedUserInfo = OutlineFontDefaults.addMissingFontConfigs(userInfo: userInfo)
			AppDefaults.store.set(updatedUserInfo, forKey: Key.outlineFonts)
		}

		Self.shared.upgradedDefaultsToV3dot2 = true
	}
	
}

/// What AppDefaults needs from the store for settings that sync between devices.
protocol SyncedKeyValueStore: AnyObject {
	func string(forKey aKey: String) -> String?
	func bool(forKey aKey: String) -> Bool
	func object(forKey aKey: String) -> Any?
	func set(_ anObject: Any?, forKey aKey: String)
}

extension UserDefaults: SyncedKeyValueStore {}
extension NSUbiquitousKeyValueStore: SyncedKeyValueStore {}
