//
//  AppDelegate.swift
//  Zavala
//
//  Created by Maurice Parker on 11/5/20.
//

import UIKit
import Foundation
import OSLog
import Intents
import VinOutlineKit
import VinUtility

@MainActor var appDelegate: AppDelegate!

extension Selector {
	static let showSettings = #selector(FileActionResponder.showSettings(_:))
	static let sync = #selector(FileActionResponder.sync(_:))
	static let importMarkdown = #selector(FileActionResponder.importMarkdown(_:))
	static let importHTML = #selector(FileActionResponder.importHTML(_:))
	static let importOPML = #selector(FileActionResponder.importOPML(_:))
	static let createOutline = #selector(FileActionResponder.createOutline(_:))
	static let newWindow = #selector(AppDelegate.newWindow(_:))
	static let showOpenQuickly = #selector(FileActionResponder.showOpenQuickly(_:))
	static let zoomIn = #selector(AppDelegate.zoomIn(_:))
	static let zoomOut = #selector(AppDelegate.zoomOut(_:))
	static let actualSize = #selector(AppDelegate.actualSize(_:))
	static let showHelp = #selector(AppDelegate.showHelp(_:))
	static let showCommunity = #selector(AppDelegate.showCommunity(_:))
	static let feedback = #selector(AppDelegate.feedback(_:))
	static let editShortcutsMenu = #selector(AppDelegate.editShortcutsMenu(_:))

}

@MainActor
@objc public protocol FileActionResponder {
	@objc func showSettings(_ sender: Any?)
	@objc func sync(_ sender: Any?)
	@objc func importMarkdown(_ sender: Any?)
	@objc func importHTML(_ sender: Any?)
	@objc func importOPML(_ sender: Any?)
	@objc func createOutline(_ sender: Any?)
	@objc func showOpenQuickly(_ sender: Any?)
}

@main
class AppDelegate: UIResponder, UIApplicationDelegate, FileActionResponder {
	
	public private(set) var accountManager: AccountManager!

	private var webImportQueuePresenter: WebImportQueuePresenter?

	let showSettings = UIKeyCommand(title: .settingsEllipsisControlLabel,
									image: .settings,
									action: .showSettings,
									input: ",",
									modifierFlags: [.command])

	let deleteOutlineCommand = UICommand(title: .deleteOutlineControlLabel, image: .delete, action: .deleteOutline)

	let syncCommand = UIKeyCommand(title: .syncControlLabel,
								   image: .sync,
								   action: .sync,
								   input: "r",
								   modifierFlags: [.command])
	
	let exportOPMLsCommand = UIKeyCommand(title: .exportOPMLEllipsisControlLabel,
										  action: .exportOPMLs,
										  input: "e",
										  modifierFlags: [.shift, .command])
	
	let exportPDFDocsCommand = UICommand(title: .exportPDFDocEllipsisControlLabel, action: .exportPDFDocs)

	let exportPDFListsCommand = UICommand(title: .exportPDFListEllipsisControlLabel, action: .exportPDFLists)

	let exportHTMLDocsCommand = UICommand(title: .exportHTMLDocEllipsisControlLabel, action: .exportHTMLDocs)

	let exportHTMLListsCommand = UICommand(title: .exportHTMLListEllipsisControlLabel, action: .exportHTMLLists)

	let exportMarkdownDocsCommand = UICommand(title: .exportMarkdownDocEllipsisControlLabel, action: .exportMarkdownDocs)
	
	let exportMarkdownListsCommand = UIKeyCommand(title: .exportMarkdownListEllipsisControlLabel,
												  action: .exportMarkdownLists,
												  input: "e",
												  modifierFlags: [.control, .command])
	
	let importMarkdownCommand = UICommand(title: .importMarkdownEllipsisControlLabel, action: .importMarkdown)

	let importHTMLCommand = UICommand(title: .importHTMLEllipsisControlLabel, action: .importHTML)

	let importOPMLCommand = UIKeyCommand(title: .importOPMLEllipsisControlLabel,
										 action: .importOPML,
										 input: "i",
										 modifierFlags: [.shift, .command])
	
	let newWindowCommand = UIKeyCommand(title: .newMainWindowControlLabel,
										image: .newWindow,
										action: .newWindow,
										input: "n",
										modifierFlags: [.alternate, .command])
	
	let newOutlineCommand = UIKeyCommand(title: .newOutlineControlLabel,
										 image: .newOutline,
										 action: .createOutline,
										 input: "n",
										 modifierFlags: [.command])
	
	let deleteCommand = UIKeyCommand(title: .deleteControlLabel,
									 image: .delete,
									 action: .delete,
									 input: "\u{8}",
									 modifierFlags: [])
	
	let goBackwardOneCommand = UIKeyCommand(title: .backControlLabel,
											image: .goBackward,
											action: .goBackwardOne,
											input: "[",
											modifierFlags: [.command])
	
	let goForwardOneCommand = UIKeyCommand(title: .forwardControlLabel,
										   image: .goForward,
										   action: .goForwardOne,
										   input: "]",
										   modifierFlags: [.command])
	
	let addRowAboveCommand = UIKeyCommand(title: .addRowAboveControlLabel,
										  image: .add,
										  action: .addRowAbove,
										  input: "\n",
										  modifierFlags: [.shift])
	
	let addRowBelowCommand = UIKeyCommand(title: .addRowBelowControlLabel,
										  action: .addRowBelow,
										  input: "\n",
										  modifierFlags: [.control])
	
	let createRowInsideCommand = UIKeyCommand(title: .addRowInsideControlLabel,
											  action: .createRowInside,
											  input: "}",
											  modifierFlags: [.command])
	
	let createRowOutsideCommand = UIKeyCommand(title: .addRowOutsideControlLabel,
											   action: .createRowOutside,
											   input: "{",
											   modifierFlags: [.command])
	
	let deleteCurrentRowsCommand = UIKeyCommand(title: .deleteRowsControlLabel,
												image: .delete,
												action: .deleteCurrentRows,
												input: UIKeyCommand.inputDelete,
												modifierFlags: [.shift, .command])
	
	let groupCurrentRowsCommand = UIKeyCommand(title: .groupRowsControlLabel,
											   image: .groupRows,
											   action: .groupCurrentRows,
											   input: "g",
											   modifierFlags: [.alternate, .command])
	
	let sortCurrentRowsCommand = UIKeyCommand(title: .sortRowsControlLabel,
											  image: .sort,
											  action: .sortCurrentRows,
											  input: "s",
											  modifierFlags: [.alternate, .command])
	
	let duplicateRowsCommand = UIKeyCommand(title: .duplicateRowsControlLabel,
											image: .duplicate,
											action: .duplicateCurrentRows,
											input: "r",
											modifierFlags: [.command, .control])
	
	let moveRowsLeftCommand = UIKeyCommand(title: .moveLeftControlLabel,
										   image: .moveLeft,
										   action: .moveCurrentRowsLeft,
										   input: UIKeyCommand.inputLeftArrow,
										   modifierFlags: [.control, .command])
	
	let moveRowsRightCommand = UIKeyCommand(title: .moveRightControlLabel,
											image: .moveRight,
											action: .moveCurrentRowsRight,
											input: UIKeyCommand.inputRightArrow,
											modifierFlags: [.control, .command])
	
	let moveRowsUpCommand = UIKeyCommand(title: .moveUpControlLabel,
										 image: .moveUp,
										 action: .moveCurrentRowsUp,
										 input: UIKeyCommand.inputUpArrow,
										 modifierFlags: [.control, .command])
	
	let moveRowsDownCommand = UIKeyCommand(title: .moveDownControlLabel,
										   image: .moveDown,
										   action: .moveCurrentRowsDown,
										   input: UIKeyCommand.inputDownArrow,
										   modifierFlags: [.control, .command])
	
	let toggleCompleteRowsCommand = UIKeyCommand(title: .completeControlLabel,
												 image: .completeRow,
												 action: .toggleCompleteRows,
												 input: "\n",
												 modifierFlags: [.command])
	
	let deleteCompletedRowsCommand = UIKeyCommand(title: .deleteCompletedRowsControlLabel,
												  image: .delete,
												  action: .deleteCompletedRows,
												  input: "d",
												  modifierFlags: [.command])
	
	let rowNotesCommand = UIKeyCommand(title: .addNoteControlLabel,
									   image: .noteAdd,
									   action: .toggleRowNotes,
									   input: "-",
									   modifierFlags: [.control])
	
	let deleteRowNotesCommand = UIKeyCommand(title: .deleteNoteControlLabel,
											 image: .noteDelete,
											 action: .deleteRowNotes,
											 input: "-",
											 modifierFlags: [.control, .shift])

	let editShortcutsMenuCommand = UICommand(title: .editShortcutsMenuControlLabel, action: .editShortcutsMenu)

	let toggleBoldCommand: UIKeyCommand = {
		let boldFont = UIFont.boldSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .body).pointSize)
		let attributedTitle = NSAttributedString(string: .boldControlLabel, attributes: [.font: boldFont])
		let keyCommand = UIKeyCommand(title: .boldControlLabel, action: .toggleBoldface, input: "b", modifierFlags: [.command])
		keyCommand.setValue(attributedTitle, forKey: "attributedTitle")
		keyCommand.image = .bold
		return keyCommand
	}()
	
	let toggleItalicsCommand: UIKeyCommand = {
		let italicFont = UIFont.italicSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .body).pointSize)
		let attributedTitle = NSAttributedString(string: .italicControlLabel, attributes: [.font: italicFont])
		let keyCommand = UIKeyCommand(title: .italicControlLabel, action: .toggleItalics, input: "i", modifierFlags: [.command])
		keyCommand.setValue(attributedTitle, forKey: "attributedTitle")
		keyCommand.image = .italic
		return keyCommand
	}()

	let toggleCodeInlineCommand: UIKeyCommand = {
		let monoFont = UIFont.monospacedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .body).pointSize, weight: .regular)
		let attributedTitle = NSAttributedString(string: .codeInlineControlLabel, attributes: [.font: monoFont])
		let keyCommand = UIKeyCommand(title: .codeInlineControlLabel, action: .toggleCodeInline, input: "c", modifierFlags: [.command, .alternate, .control])
		keyCommand.setValue(attributedTitle, forKey: "attributedTitle")
		keyCommand.image = .codeInline
		return keyCommand
	}()

	let toggleHighlightCommand: UIKeyCommand = {
		let attributedTitle = NSAttributedString(string: .highlightControlLabel, attributes: [.textHighlightStyle: NSAttributedString.TextHighlightStyle.default])
		let keyCommand = UIKeyCommand(title: .highlightControlLabel, action: .toggleHighlight, input: "h", modifierFlags: [.command, .alternate, .control])
		keyCommand.setValue(attributedTitle, forKey: "attributedTitle")
		keyCommand.image = .highlight
		return keyCommand
	}()

	let insertImageCommand = UIKeyCommand(title: .insertImageEllipsisControlLabel,
										  image: .insertImage,
										  action: .insertImage,
										  input: "i",
										  modifierFlags: [.alternate, .command])
	
	let linkCommand = UIKeyCommand(title: .linkEllipsisControlLabel,
								   image: .link,
								   action: .editLink,
								   input: "k",
								   modifierFlags: [.command])
	
	let copyRowLinkCommand = UICommand(title: .copyRowLinkControlLabel, action: .copyRowLink)

	let copyDocumentLinkCommand = UICommand(title: .copyDocumentLinkControlLabel, action: .copyDocumentLink)

	let sortByTitleCommand = UICommand(title: .titleLabel, action: .sortByTitle)
	let sortByCreatedCommand = UICommand(title: .createdControlLabel, action: .sortByCreated)
	let sortByUpdatedCommand = UICommand(title: .updatedControlLabel, action: .sortByUpdated)
	let sortAscendingCommand = UICommand(title: .ascendingControlLabel, action: .sortAscending)
	let sortDescendingCommand = UICommand(title: .descendingControlLabel, action: .sortDescending)

	let focusInCommand = UIKeyCommand(title: .focusInControlLabel,
									  image: .focusActive,
									  action: .focusIn,
									  input: UIKeyCommand.inputRightArrow,
									  modifierFlags: [.alternate, .command])
	
	let focusOutCommand = UIKeyCommand(title: .focusOutControlLabel,
									   image: .focusInactive,
									   action: .focusOut,
									   input: UIKeyCommand.inputLeftArrow,
									   modifierFlags: [.alternate, .command])

	let toggleFilterOnCommand = UIKeyCommand(title: .turnFilterOnControlLabel,
											 image: .filter,
											 action: .toggleFilterOn,
											 input: "h",
											 modifierFlags: [.shift, .command])
	
	let toggleCompletedFilterCommand = UICommand(title: .filterCompletedControlLabel, action: .toggleCompletedFilter)
	
	let toggleNotesFilterCommand = UICommand(title: .filterNotesControlLabel, action: .toggleNotesFilter)
	
	let expandAllInOutlineCommand = UIKeyCommand(title: .expandAllInOutlineControlLabel,
												 image: .expandAll,
												 action: .expandAllInOutline,
												 input: "9",
												 modifierFlags: [.control, .command])
	
	let collapseAllInOutlineCommand = UIKeyCommand(title: .collapseAllInOutlineControlLabel,
												   image: .collapseAll,
												   action: .collapseAllInOutline,
												   input: "0",
												   modifierFlags: [.control, .command])
	
	let expandAllCommand = UIKeyCommand(title: .expandAllInRowControlLabel,
										action: .expandAll,
										input: "9",
										modifierFlags: [.alternate, .command])
	
	let collapseAllCommand = UIKeyCommand(title: .collapseAllInRowControlLabel,
										  action: .collapseAll,
										  input: "0",
										  modifierFlags: [.alternate, .command])
	
	let expandCommand = UIKeyCommand(title: .expandControlLabel,
									 action: .expand,
									 input: "9",
									 modifierFlags: [.command])
	
	let collapseCommand = UIKeyCommand(title: .collapseControlLabel,
									   action: .collapse,
									   input: "0",
									   modifierFlags: [.command])
	
	let collapseParentRowCommand = UIKeyCommand(title: .collapseParentRowControlLabel,
												action: .collapseParentRow,
												input: "0",
												modifierFlags: [.control, .alternate, .command])
	
	let zoomInCommand = UIKeyCommand(title: .zoomInControlLabel,
									 image: .zoomIn,
									 action: .zoomIn,
									 input: ">",
									 modifierFlags: [.command])
	
	let zoomOutCommand = UIKeyCommand(title: .zoomOutControlLabel,
									  image: .zoomOut,
									  action: .zoomOut,
									  input: "<",
									  modifierFlags: [.command])
	
	let actualSizeCommand = UICommand(title: .actualSizeControlLabel, image: .zoomActual, action: .actualSize)
	
	let showHelpCommand = UICommand(title: .appHelpControlLabel, image: .help, action: .showHelp)

	let showCommunityCommand = UICommand(title: .communityControlLabel, image: .community, action: .showCommunity)

	let feedbackCommand = UICommand(title: .feedbackControlLabel, image: .email, action: .feedback)

	let showOpenQuicklyCommand = UIKeyCommand(title: .openQuicklyEllipsisControlLabel,
											  image: .openQuickly,
											  action: .showOpenQuickly,
											  input: "o",
											  modifierFlags: [.shift, .command])
	
	let printDocsCommand = UIKeyCommand(title: .printDocEllipsisControlLabel,
										action: .printDocs,
										input: "p",
										modifierFlags: [.alternate, .command])
	
	let printListsCommand = UIKeyCommand(title: .printListControlEllipsisLabel,
										 action: .printLists,
										 input: "p",
										 modifierFlags: [.command])

	let printScreensCommand = UIKeyCommand(title: .printScreenControlEllipsisLabel,
										   action: .printScreens,
										   input: "p",
										   modifierFlags: [.control, .command])

	let shareCommand = UICommand(title: .shareEllipsisControlLabel, image: .share, action: .share)

	let manageSharingCommand = UICommand(title: .manageSharingEllipsisControlLabel, action: .manageSharing)
	
	let showGetInfoCommand = UIKeyCommand(title: .getInfoControlLabel,
										  image: .getInfo,
										  action: .showGetInfo,
										  input: "i",
										  modifierFlags: [.control, .command])

	let duplicateOutlineCommand = UICommand(title: .duplicateOutlineControlLabel, image: .duplicate, action: .duplicateOutlines)

	let addLockCommand = UICommand(title: .addLockControlLabel, image: .lock, action: .addLock)
	let removeLockCommand = UICommand(title: .removeLockControlLabel, image: .lockOpen, action: .removeLock)
	let lockNowCommand = UIKeyCommand(title: .lockNowControlLabel,
									  image: .lockNow,
									  action: .lockNow,
									  input: "l",
									  modifierFlags: [.control, .command])

	var mainCoordinator: MainCoordinator? {
		return UIApplication.shared.foregroundActiveScene?.keyWindow?.rootViewController as? MainCoordinator
	}
	
	private var history = [Pin]()
	private var documentIndexer: DocumentIndexer?
	let shortcutRunner = ShortcutRunner()
	private var logger = Logger(subsystem: Bundle.main.bundleIdentifier!, category: "Zavala")
	
	#if targetEnvironment(macCatalyst)
	var appKitPlugin: AppKitPlugin?
	#endif

	func application(_ application: UIApplication, willFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
		appDelegate = self

		if TestHost.isActive {
			accountManager = AccountManager(accountsFolderPath: TestHost.accountsFolderPath, errorHandler: self)
			let _ = OutlineFontCache.shared
			return true
		}

		let oldDocumentAccountURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
		let oldDocumentAccountsFolder = oldDocumentAccountURL.appendingPathComponent("Accounts").absoluteString

		let oldDocumentAccountsFolderPath = String(oldDocumentAccountsFolder.suffix(from: oldDocumentAccountsFolder.index(oldDocumentAccountsFolder.startIndex, offsetBy: 7)))
		
		let appGroup = Bundle.main.object(forInfoDictionaryKey: "AppGroup") as! String
		let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
		let documentAccountsFolderPath = containerURL!.appendingPathComponent("Accounts").path
		
		// Migrate test users to the Mac App Store version
		if FileManager.default.fileExists(atPath: oldDocumentAccountsFolderPath) && !FileManager.default.fileExists(atPath: documentAccountsFolderPath) {
			try? FileManager.default.moveItem(atPath: oldDocumentAccountsFolderPath, toPath: documentAccountsFolderPath)
		}
		
		accountManager = AccountManager(accountsFolderPath: documentAccountsFolderPath, errorHandler: self)
		let _ = OutlineFontCache.shared
		
		return true
	}
	
	func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
		AppDefaults.registerDefaults()

		let _ = LockSessionManager.shared

		Outline.encryptionServiceProvider = { outlineID in
			guard let key = try? LockKeyManager.retrieveKey(for: outlineID) else { return nil }
			return OutlineEncryptionService(key: key)
		}

		NotificationCenter.default.addObserver(self, selector: #selector(checkForUserDefaultsChanges), name: UserDefaults.didChangeNotification, object: nil)
		NotificationCenter.default.addObserver(self, selector: #selector(willEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
		NotificationCenter.default.addObserver(self, selector: #selector(didEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
		
		NotificationCenter.default.addObserver(self, selector: #selector(pinWasVisited), name: .PinWasVisited, object: nil)
		NotificationCenter.default.addObserver(self, selector: #selector(accountDocumentsDidChange), name: .AccountDocumentsDidChange, object: nil)
		NotificationCenter.default.addObserver(self, selector: #selector(accountManagerAccountsDidChange), name: .AccountManagerAccountsDidChange, object: nil)
		NotificationCenter.default.addObserver(self, selector: #selector(accountMetadataDidChange), name: .AccountMetadataDidChange, object: nil)
		NotificationCenter.default.addObserver(self, selector: #selector(documentTitleDidChange), name: .DocumentTitleDidChange, object: nil)
		NotificationCenter.default.addObserver(self, selector: #selector(lockStateDidChange), name: .DocumentIsLockedDidChange, object: nil)
		NotificationCenter.default.addObserver(self, selector: #selector(lockStateDidChange), name: .LockSessionDidClose, object: nil)
		NotificationCenter.default.addObserver(self, selector: #selector(lockStateDidChange), name: .LockSessionDidOpen, object: nil)
		NotificationCenter.default.addObserver(self, selector: #selector(managedResourceFileRepeatedlyFailedToSave(_:)), name: .ManagedResourceFileRepeatedlyFailedToSave, object: nil)

		#if targetEnvironment(macCatalyst)
		guard let pluginPath = (Bundle.main.builtInPlugInsPath as NSString?)?.appendingPathComponent("AppKitPlugin.bundle"),
			  let bundle = Bundle(path: pluginPath),
			  let cls = bundle.principalClass as? NSObject.Type,
			  let appKitPlugin = cls.init() as? AppKitPlugin else { return true }
		
		self.appKitPlugin = appKitPlugin
		appKitPlugin.setDelegate(self)
		appKitPlugin.start()
		#endif

		// Before the guard below: the test host indexes too (every edit reindexes its outline), and those writes
		// must not reach the real Spotlight index.
		if TestHost.isActive {
			DocumentIndexer.searchableIndex = InMemorySearchableIndex()
		}

		guard !TestHost.isActive else { return true }

		UIApplication.shared.registerForRemoteNotifications()
		NSUbiquitousKeyValueStore.default.synchronize()
		
		documentIndexer = DocumentIndexer()
		if #available(iOS 27.0, *) {
			NoteIndexer.start()
		}

		// Observe the shared Share extension queue so a running app imports web pages the moment the
		// extension writes one, without needing to be activated or opened via URL scheme.
		webImportQueuePresenter = WebImportQueuePresenter {
			Task { @MainActor in
				NotificationCenter.default.post(name: .PendingWebImportsAvailable, object: nil)
			}
		}
		if let webImportQueuePresenter {
			NSFileCoordinator.addFilePresenter(webImportQueuePresenter)
		}

		return true
	}

	func applicationWillTerminate(_ application: UIApplication) {
	#if targetEnvironment(macCatalyst)
		appKitPlugin?.stop()
	#endif
	}
	
	func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable : Any], fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
		Task { @MainActor in
			if UIApplication.shared.applicationState == .background {
				accountManager.resume()
			}
			await accountManager.receiveRemoteNotification(userInfo: userInfo)
			if UIApplication.shared.applicationState == .background {
				await accountManager.suspend()
			}
			completionHandler(.newData)
		}
	}
	
	// MARK: API
	
	func openHistoryItem(index: Int) {
		loadHistoryIfNecessary()
		let pin = history[index]
		
		if let mainSplitViewController = mainCoordinator as? MainSplitViewController {
			Task {
				await mainSplitViewController.handlePin(pin)
			}
		} else {
			let activity = NSUserActivity(activityType: NSUserActivity.ActivityType.openEditor)
			activity.userInfo = [Pin.UserInfoKeys.pin: pin.userInfo]
			UIApplication.shared.requestSceneSessionActivation(nil, userActivity: activity, options: nil, errorHandler: nil)
		}
		
	}

	func runShortcut(index: Int) {
		let shortcutName = AppDefaults.shared.shortcutsMenuEntries[index]
		shortcutRunner.runShortcut(named: shortcutName)
	}

	// MARK: UISceneSession Lifecycle

	func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
		switch options.userActivities.first?.activityType {
		case NSUserActivity.ActivityType.openEditor, NSUserActivity.ActivityType.newOutline:
			return UISceneConfiguration(name: "Outline Editor Configuration", sessionRole: connectingSceneSession.role)
		case NSUserActivity.ActivityType.openQuickly:
			return UISceneConfiguration(name: "Open Quickly Configuration", sessionRole: connectingSceneSession.role)
		case NSUserActivity.ActivityType.viewImage:
			return UISceneConfiguration(name: "Image Configuration", sessionRole: connectingSceneSession.role)
		case NSUserActivity.ActivityType.showAbout:
			return UISceneConfiguration(name: "About Configuration", sessionRole: connectingSceneSession.role)
		case NSUserActivity.ActivityType.showSettings:
			return UISceneConfiguration(name: "Settings Configuration", sessionRole: connectingSceneSession.role)
		case NSUserActivity.ActivityType.editShortcutsMenu:
			return UISceneConfiguration(name: "Edit Shortcuts Menu Configuration", sessionRole: connectingSceneSession.role)
		default:
			guard options.userActivities.first?.userInfo == nil else {
				return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
			}
			guard AppDefaults.shared.lastMainWindowWasClosed else {
				return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
			}
			if AppDefaults.shared.enableMainWindowAsDefault {
				return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
			} else {
				return UISceneConfiguration(name: "Open Quickly Configuration", sessionRole: connectingSceneSession.role)
			}
		}
	}

	// MARK: Actions

	@objc func showSettings(_ sender: Any?) {
		let userActivity = NSUserActivity(activityType: NSUserActivity.ActivityType.showSettings)
		let scene = UIApplication.shared.connectedScenes.first(where: { $0.delegate is SettingsSceneDelegate})
		UIApplication.shared.requestSceneSessionActivation(scene?.session, userActivity: userActivity, options: nil, errorHandler: nil)
	}
	
	@objc func sync(_ sender: Any?) {
		Task {
			await accountManager.sync()
		}
	}

	@objc func importMarkdown(_ sender: Any?) {
		#if targetEnvironment(macCatalyst)
		appKitPlugin?.importMarkdown()
		#endif
	}

	@objc func importHTML(_ sender: Any?) {
		#if targetEnvironment(macCatalyst)
		appKitPlugin?.importHTML()
		#endif
	}

	@objc func importOPML(_ sender: Any?) {
		#if targetEnvironment(macCatalyst)
		appKitPlugin?.importOPML()
		#endif
	}

	@objc func newWindow(_ sender: Any?) {
		let userActivity = NSUserActivity(activityType: NSUserActivity.ActivityType.newWindow)
		UIApplication.shared.requestSceneSessionActivation(nil, userActivity: userActivity, options: nil, errorHandler: nil)
	}
	
	@objc func createOutline(_ sender: Any?) {
		let activity = NSUserActivity(activityType: NSUserActivity.ActivityType.newOutline)
		UIApplication.shared.requestSceneSessionActivation(nil, userActivity: activity, options: nil, errorHandler: nil)
	}
	
	@objc func zoomIn(_ sender: Any?) {
		AppDefaults.shared.textZoom = AppDefaults.shared.textZoom + 1
	}
	
	@objc func zoomOut(_ sender: Any?) {
		AppDefaults.shared.textZoom = AppDefaults.shared.textZoom - 1
	}
	
	@objc func actualSize(_ sender: Any?) {
		AppDefaults.shared.textZoom = 0
	}

	@objc func editShortcutsMenu(_ sender: Any?) {
		mainCoordinator?.editShortcutsMenu()
	}

	@objc func showHelp(_ sender: Any?) {
		UIApplication.shared.open(URL(string: .helpURL)!)
	}

	@objc func showCommunity(_ sender: Any?) {
		UIApplication.shared.open(URL(string: .communityURL)!)
	}

	@objc func feedback(_ sender: Any?) {
		UIApplication.shared.open(URL(string: .feedbackURL)!)
	}

	@objc func showOpenQuickly(_ sender: Any?) {
		let activity = NSUserActivity(activityType: NSUserActivity.ActivityType.openQuickly)
		UIApplication.shared.requestSceneSessionActivation(nil, userActivity: activity, options: nil, errorHandler: nil)
	}

	@objc func showAbout(_ sender: Any?) {
		let activity = NSUserActivity(activityType: NSUserActivity.ActivityType.showAbout)
		UIApplication.shared.requestSceneSessionActivation(nil, userActivity: activity, options: nil, errorHandler: nil)
	}

	// MARK: Menu

	override func buildMenu(with builder: UIMenuBuilder) {
		super.buildMenu(with: builder)

		guard builder.system == UIMenuSystem.main else { return }

		// Application Menu
		let settingsMenu = UIMenu(title: "", options: .displayInline, children: [showSettings])
		builder.replace(menu: .preferences, with: settingsMenu)
		
		#if targetEnvironment(macCatalyst)
		let aboutMenuTitle = builder.menu(for: .about)?.children.first?.title ?? String.aboutZavala
		let showAboutCommand = UICommand(title: aboutMenuTitle, image: .getInfo, action: #selector(showAbout(_:)))
		builder.replace(menu: .about, with: UIMenu(options: .displayInline, children: [showAboutCommand]))
		#endif
		
		// File Menu
		builder.remove(menu: .newItem)
		builder.remove(menu: .open)
		builder.remove(menu: .openRecent)
		builder.remove(menu: .document)

		let newMenu = UIMenu(title: "", options: .displayInline, children: [newOutlineCommand, newWindowCommand, showOpenQuicklyCommand])
		builder.insertChild(newMenu, atStartOfMenu: .file)

		let syncMenu = UIMenu(title: "", options: .displayInline, children: [syncCommand])
		builder.insertChild(syncMenu, atEndOfMenu: .file)

		let outline = mainCoordinator?.editorViewController?.outline
		let isLocked = outline?.isLocked == true
		let isCollaborating = outline?.isCollaborating == true

		var outlineFileMenuChildren = [UIMenuElement]()
		outlineFileMenuChildren.append(showGetInfoCommand)
		outlineFileMenuChildren.append(duplicateOutlineCommand)

		if isLocked {
			outlineFileMenuChildren.append(removeLockCommand)
			if let outline, LockSessionManager.shared.isUnlocked(outline.id) {
				outlineFileMenuChildren.append(lockNowCommand)
			}
		} else if !isCollaborating {
			outlineFileMenuChildren.append(addLockCommand)
		}

		let outlineFileMenu = UIMenu(title: "", options: .displayInline, children: outlineFileMenuChildren)
		builder.insertChild(outlineFileMenu, atEndOfMenu: .file)

		let deleteOutlineMenu = UIMenu(title: "", options: .displayInline, children: [deleteOutlineCommand])
		builder.insertChild(deleteOutlineMenu, atEndOfMenu: .file)

		var sharingMenuChildren: [UIMenuElement] = [shareCommand]
		if !isLocked {
			sharingMenuChildren.append(manageSharingCommand)
		}
		let sharingMenu = UIMenu(title: "", options: .displayInline, children: sharingMenuChildren)
		builder.insertChild(sharingMenu, atEndOfMenu: .file)

		let importMenu = UIMenu(title: .importControlLabel, image: .importDocument, children: [importMarkdownCommand, importHTMLCommand, importOPMLCommand])
		let exportMenu = UIMenu(title: .exportControlLabel, image: .export, children: [exportPDFDocsCommand,
																					   exportPDFListsCommand,
																					   exportHTMLDocsCommand,
																					   exportHTMLListsCommand,
																					   exportMarkdownDocsCommand,
																					   exportMarkdownListsCommand,
																					   exportOPMLsCommand])
		let importExportMenu = UIMenu(title: "", options: .displayInline, children: [importMenu, exportMenu])
		builder.insertChild(importExportMenu, atEndOfMenu: .file)

		let printMenu = UIMenu(title: .printControlLabel, image: .print, children: [printDocsCommand, printListsCommand, printScreensCommand])
		let printInlineMenu = UIMenu(title: "", options: .displayInline, children: [printMenu])
		builder.insertChild(printInlineMenu, atEndOfMenu: .file)

		// Edit
		builder.replaceChildren(ofMenu: .standardEdit) { oldElements in
			var newElements = [UIMenuElement]()
			for oldElement in oldElements {
				if let oldCommand = oldElement as? UICommand {
					switch oldCommand.action {
					case #selector(UIResponderStandardEditActions.delete):
						newElements.append(deleteCommand)
					case #selector(UIResponderStandardEditActions.copy):
						newElements.append(oldElement)
						newElements.append(copyRowLinkCommand)
						newElements.append(copyDocumentLinkCommand)
					case #selector(UIResponderStandardEditActions.pasteAndMatchStyle):
						break
					default:
						newElements.append(oldElement)
					}
				}
			}
			return newElements
		}
		
		let imageMenu = UIMenu(title: "", options: .displayInline, children: [insertImageCommand])
		builder.insertSibling(imageMenu, afterMenu: .standardEdit)

		builder.remove(menu: .spelling)
		builder.remove(menu: .substitutions)

		// Format
		linkCommand.state = mainCoordinator?.isLinkToggledOn ?? false ? .on : .off
		toggleCodeInlineCommand.state = mainCoordinator?.isCodeInlineToggledOn ?? false ? .on : .off
		toggleHighlightCommand.state = mainCoordinator?.isHighlightToggledOn ?? false ? .on : .off

		builder.remove(menu: .format)
		let formatMenu = UIMenu(title: .formatControlLabel, children: [linkCommand, toggleBoldCommand, toggleItalicsCommand, toggleCodeInlineCommand, toggleHighlightCommand])
		builder.insertSibling(formatMenu, afterMenu: .edit)

		// View Menu
		let zoomMenu = UIMenu(title: "", options: .displayInline, children: [zoomInCommand, zoomOutCommand, actualSizeCommand])
		builder.insertChild(zoomMenu, atStartOfMenu: .view)
		
		let expandCollapseMenu = UIMenu(title: "",
										options: .displayInline,
										children: [expandAllInOutlineCommand, expandAllCommand, expandCommand, collapseAllInOutlineCommand, collapseAllCommand, collapseCommand, collapseParentRowCommand])
		builder.insertChild(expandCollapseMenu, atStartOfMenu: .view)
		
		let toggleFilterOutlineMenu = UIMenu(title: "", options: .displayInline, children: [toggleFilterOnCommand, toggleCompletedFilterCommand, toggleNotesFilterCommand])
		builder.insertChild(toggleFilterOutlineMenu, atStartOfMenu: .view)

		let focusMenu = UIMenu(title: "", options: .displayInline, children: [focusInCommand, focusOutCommand])
		builder.insertChild(focusMenu, atStartOfMenu: .view)

		let sortDocumentsField = UIMenu(title: "", options: .displayInline, children: [sortByTitleCommand, sortByCreatedCommand, sortByUpdatedCommand])
		let sortDocumentsOrdered = UIMenu(title: "", options: .displayInline, children: [sortAscendingCommand, sortDescendingCommand])
		let sortDocumentsMenu = UIMenu(title: .sortDocumentsControlLabel, image: .sort, children: [sortDocumentsField, sortDocumentsOrdered])
		builder.insertChild(sortDocumentsMenu, atStartOfMenu: .view)

		// Shortcuts Menu
		if AppDefaults.shared.showShortcutsMenu {
			var shortcutItems = [UIAction]()
			for (index, shortcutName) in AppDefaults.shared.shortcutsMenuEntries.enumerated() {
				shortcutItems.append(UIAction(title: shortcutName) { [weak self] _ in
					Task { @MainActor in
						self?.runShortcut(index: index)
					}
				})
			}
			let shortcutsListMenu = UIMenu(title: "", options: .displayInline, children: shortcutItems)

			let editShortcutsMenuMenu = UIMenu(title: "", options: .displayInline, children: [editShortcutsMenuCommand])

			let shortcutsMenu = UIMenu(title: .shortcutsControlLabel, children: [shortcutsListMenu, editShortcutsMenuMenu])
			builder.insertSibling(shortcutsMenu, afterMenu: .view)
		}

		// Outline Menu
		let mainOutlineMenu = UIMenu(title: "",
									 options: .displayInline,
									 children: [addRowAboveCommand,
												addRowBelowCommand,
												createRowInsideCommand,
												createRowOutsideCommand,
												duplicateRowsCommand,
												groupCurrentRowsCommand,
												sortCurrentRowsCommand,
												deleteCurrentRowsCommand
											   ])
		let moveRowMenu = UIMenu(title: "", options: .displayInline, children: [moveRowsLeftCommand, moveRowsRightCommand, moveRowsUpCommand, moveRowsDownCommand])
		let completeMenu = UIMenu(title: "", options: .displayInline, children: [toggleCompleteRowsCommand, deleteCompletedRowsCommand])
		let noteMenu = UIMenu(title: "", options: .displayInline, children: [rowNotesCommand, deleteRowNotesCommand])

		let outlineMenu = UIMenu(title: .outlineControlLabel, children: [mainOutlineMenu, moveRowMenu, completeMenu, noteMenu])
		builder.insertSibling(outlineMenu, afterMenu: .view)

		// History Menu
		let navigateMenu = UIMenu(title: "", options: .displayInline, children: [goBackwardOneCommand, goForwardOneCommand])
		
		var historyItems = [UIAction]()
		for (index, pin) in history.enumerated() {
			historyItems.append(UIAction(title: pin.document?.title ?? .noTitleLabel) { [weak self] _ in
				Task { @MainActor in
					self?.openHistoryItem(index: index)
				}
			})
		}
		let historyItemsMenu = UIMenu(title: "", options: .displayInline, children: historyItems)

		let historyMenu = UIMenu(title: .historyControlLabel, children: [navigateMenu, historyItemsMenu])
		builder.insertSibling(historyMenu, afterMenu: .view)

		// Help Menu
		builder.replaceChildren(ofMenu: .help, from: { _ in return [showHelpCommand, showCommunityCommand, feedbackCommand] })
	}

}

// MARK: AppKitPluginDelegate

extension AppDelegate: AppKitPluginDelegate {

	func importMarkdownFile(_ url: URL) {
		let accountID = AppDefaults.shared.lastSelectedAccountID
		guard let account = accountManager.findAccount(accountID: accountID) ?? accountManager.activeAccounts.first else { return }

		Task {
			guard let document = try? await account.importMarkdown(url, defaults: AppDefaults.shared.outlineDefaults, tags: nil) else { return }

			let activity = NSUserActivity(activityType: NSUserActivity.ActivityType.openEditor)
			activity.userInfo = [Pin.UserInfoKeys.pin: Pin(accountManager: accountManager, document: document).userInfo]
			UIApplication.shared.requestSceneSessionActivation(nil, userActivity: activity, options: nil, errorHandler: nil)
		}
	}

	func importOPMLFile(_ url: URL) {
		let accountID = AppDefaults.shared.lastSelectedAccountID
		guard let account = accountManager.findAccount(accountID: accountID) ?? accountManager.activeAccounts.first else { return }

		Task {
			guard let document = try? await account.importOPML(url, tags: nil) else { return }

			let activity = NSUserActivity(activityType: NSUserActivity.ActivityType.openEditor)
			activity.userInfo = [Pin.UserInfoKeys.pin: Pin(accountManager: accountManager, document: document).userInfo]
			UIApplication.shared.requestSceneSessionActivation(nil, userActivity: activity, options: nil, errorHandler: nil)
		}
	}

	func importHTMLFile(_ url: URL) {
		let accountID = AppDefaults.shared.lastSelectedAccountID
		guard let account = accountManager.findAccount(accountID: accountID) ?? accountManager.activeAccounts.first else { return }

		Task {
			guard let document = try? await account.importHTML(url, defaults: AppDefaults.shared.outlineDefaults, tags: nil) else { return }

			let activity = NSUserActivity(activityType: NSUserActivity.ActivityType.openEditor)
			activity.userInfo = [Pin.UserInfoKeys.pin: Pin(accountManager: accountManager, document: document).userInfo]
			UIApplication.shared.requestSceneSessionActivation(nil, userActivity: activity, options: nil, errorHandler: nil)
		}
	}

}

// MARK: ErrorHandler

extension AppDelegate: ErrorHandler {
	
	func presentError(_ error: Error, title: String) {
		if mainCoordinator?.presentedViewController == nil {
			mainCoordinator?.presentError(title: title, message: error.localizedDescription)
		}
	}
	
}

// MARK: Helpers

private extension AppDelegate {
	
	@objc func willEnterForeground() {
		checkForUserDefaultsChanges()
		accountManager.resume()
		
		Task {
			await accountManager.sync()
		}

		loadHistoryIfNecessary()
		cleanUpHistory()
		UIMenuSystem.main.setNeedsRebuild()
		updateApplicationShortcutItems()
	}
	
	@objc private func didEnterBackground() {
		// The system terminates the app if the background task isn't ended by the time it expires, so
		// whichever of the expiration handler or the sync finishes first ends it.
		var backgroundTaskID = UIBackgroundTaskIdentifier.invalid

		func endBackgroundTask() {
			guard backgroundTaskID != .invalid else { return }
			UIApplication.shared.endBackgroundTask(backgroundTaskID)
			backgroundTaskID = .invalid
		}

		backgroundTaskID = UIApplication.shared.beginBackgroundTask { [weak self] in
			self?.logger.info("CloudKit sync processing terminated for running too long.")
			endBackgroundTask()
		}

		Task {
			await accountManager.sync()
			await accountManager.suspend()
			endBackgroundTask()
		}
		
		AppDefaults.shared.documentHistory = history.map { $0.userInfo }
	}
	
	@objc nonisolated private func checkForUserDefaultsChanges() {
		Task { @MainActor in
			guard let localAccount = accountManager.localAccount else { return }
			
			if AppDefaults.shared.enableLocalAccount != localAccount.isActive {
				if AppDefaults.shared.enableLocalAccount {
					localAccount.activate()
				} else {
					localAccount.deactivate()
				}
			}
			
			let cloudKitAccount = accountManager.cloudKitAccount
			
			if AppDefaults.shared.enableCloudKit && cloudKitAccount == nil {
				accountManager.createCloudKitAccount()
			} else if !AppDefaults.shared.enableCloudKit && cloudKitAccount != nil {
				accountManager.deleteCloudKitAccount()
			}
		}
	}

	@objc func pinWasVisited(_ note: Notification) {
		guard let pin = note.object as? Pin else { return }
		
		history.removeAll(where: { $0.documentID == pin.documentID })
		history.insert(pin, at: 0)
		history = Array(history.prefix(15))
		
		UIMenuSystem.main.setNeedsRebuild()
		updateApplicationShortcutItems()
	}

	@objc func accountDocumentsDidChange() {
		cleanUpHistory()
	}

	@objc func managedResourceFileRepeatedlyFailedToSave(_ note: Notification) {
		// Several files can fail at the same time, so don't stack alerts on top of one another.
		guard mainCoordinator?.presentedViewController == nil else { return }

		var message = String.saveFailedMessage
		if let error = note.userInfo?[ManagedResourceFile.UserInfoKeys.error] as? Error {
			message += "\n\n\(error.localizedDescription)"
		}

		mainCoordinator?.presentError(title: .saveFailedTitle, message: message)
	}

	@objc func accountManagerAccountsDidChange() {
		cleanUpHistory()
	}

	@objc func accountMetadataDidChange() {
		cleanUpHistory()
	}
	
	@objc func documentTitleDidChange() {
		UIMenuSystem.main.setNeedsRebuild()
		updateApplicationShortcutItems()
	}

	@objc func lockStateDidChange() {
		UIMenuSystem.main.setNeedsRebuild()
	}

	func cleanUpHistory() {
		let allDocumentIDs = accountManager.activeDocuments.map { $0.id }
		
		for pin in history {
			if let documentID = pin.documentID {
				if !allDocumentIDs.contains(documentID) {
					history.removeFirst(object: pin)
					UIMenuSystem.main.setNeedsRebuild()
					updateApplicationShortcutItems()
				}
			}
		}
	}
	
	func loadHistoryIfNecessary() {
		guard history.isEmpty else { return }
		
		if let userInfos = AppDefaults.shared.documentHistory {
			history = userInfos.compactMap { Pin(accountManager: accountManager, userInfo: $0) }
		}
	}
	
	func updateApplicationShortcutItems() {
		var shortcutItems = [UIApplicationShortcutItem]()
		
		for (index, pin) in history.prefix(4).enumerated() {
			let title = pin.document?.title ?? .noTitleLabel
			let icon = UIApplicationShortcutIcon(templateImageName: "Outline")
			let shortcutItem = UIApplicationShortcutItem(type: "io.vincode.Zavala.open.\(index)", localizedTitle: title, localizedSubtitle: nil, icon: icon, userInfo: nil)
			shortcutItems.append(shortcutItem)
		}

		UIApplication.shared.shortcutItems = shortcutItems.reversed()
	}
}

extension Notification.Name {
	static let PendingWebImportsAvailable = Notification.Name("io.vincode.Zavala.pendingWebImportsAvailable")
}

/// Watches the shared Share extension queue file via NSFileCoordinator. When the extension performs
/// a coordinated write, `presentedItemDidChange()` fires — even while this app is only backgrounded
/// (the common case on macOS) — so the app can import the queued web page immediately instead of
/// waiting to be activated or opened via its URL scheme.
final class WebImportQueuePresenter: NSObject, NSFilePresenter {

	let presentedItemURL: URL?
	let presentedItemOperationQueue = OperationQueue()

	private let onChange: @Sendable () -> Void

	init?(onChange: @escaping @Sendable () -> Void) {
		guard let fileURL = WebImportQueue.fileURL else {
			return nil
		}
		self.presentedItemURL = fileURL
		self.onChange = onChange
		super.init()
	}

	func presentedItemDidChange() {
		onChange()
	}

}

