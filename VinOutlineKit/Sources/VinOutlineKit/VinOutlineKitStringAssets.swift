//
//  VinOutlineKitStringAssets.swift
//  
//
//  Created by Maurice Parker on 10/6/22.
//
import Foundation

extension String {
	
    static let accountOnMyMac = String(localized: "label.text.on-my-mac", bundle: .module, comment: "Local Account Name: On My Mac")
	static let accountOnMyIPad = String(localized: "label.text.on-my-ipad", bundle: .module, comment: "Local Account Name: On My iPad")
	static let accountOnMyIPhone = String(localized: "label.text.on-my-iphone", bundle: .module, comment: "Local Account Name: On My iPhone")
	static let accountICloud = String(localized: "iCloud", bundle: .module, comment: "iCloud Account Name: iCloud")

	static let noTitle = String(localized: "label.text.no-title", bundle: .module, comment: "Label: (No Title)")
	static let all = String(localized: "label.text.all", bundle: .module, comment: "Label: All")
	static let search = String(localized: "label.text.search", bundle: .module,  comment: "Label: Search")

	static let noneControlLabel = String(localized: "button.text.none", bundle: .module,  comment: "Button: None")
	static let simpleControlLabel = String(localized: "button.text.simple", bundle: .module,  comment: "Button: Simple")
	static let decimalControlLabel = String(localized: "button.text.decimal", bundle: .module,  comment: "Button: Decimal")
	static let legalControlLabel = String(localized: "button.text.legal", bundle: .module,  comment: "Button: Legal")

	static let accountErrorImportRead = String(localized: "label.text.unable-to-read-import-file",
                                               bundle: .module, comment: "Label: Unable to read the import file.")
	static let accountErrorMarkdownParse = String(localized: "label.text.unable-to-process-markdown",
											  bundle: .module, comment: "Label: Unable to process the Markdown data.")
	static let accountErrorOPMLParse = String(localized: "label.text.unable-to-process-opml",
                                              bundle: .module, comment: "Label: Unable to process the OPML data.")
	static let accountErrorWebPageDownload = String(localized: "label.text.unable-to-download-web-page",
												  bundle: .module, comment: "Label: Unable to download the web page.")
	static let accountErrorWebPageParse = String(localized: "label.text.unable-to-process-web-page",
												  bundle: .module, comment: "Label: Unable to extract readable content from the web page.")
	static let accountErrorRenameTagExists = String(localized: "label.text.tag-already-exists",
                                                    bundle: .module, comment: "Label: This Tag name already exists. Please choose a different name.")
	static let accountErrorRenameTagEmpty = String(localized: "label.text.tag-name-empty",
												   bundle: .module, comment: "Label: A Tag name can't be empty. Please choose a different name.")
	static let accountErrorScopedResource =	String(localized: "label.text.unable-to-access-security-scoped-resoruces",
                                                   bundle: .module, comment: "Label: Unable to access security scoped resource.")

	static let rowDeserializationError = String(localized: "label.text.unable-to-deserialize-row-data",
                                                bundle: .module, comment: "Label: Unable to deserialize the row data.")

	static let outlineErrorUnreadableTitle = String(localized: "label.text.unable-to-read-outline",
													bundle: .module, comment: "Alert Title: Unable to Read Outline")

	static func outlineErrorRowsFileUnreadableCopyKept(outlineTitle: String, copyName: String) -> String {
		return String(localized: "label.text.unable-to-read-outline-copy-kept-message-\(outlineTitle)-\(copyName)",
					  bundle: .module,
					  comment: "Alert Message: Zavala couldn't read the rows of “Outline Title”, so it opened without them. A copy of the unreadable file was kept as “File Name”.")
	}

	static func outlineErrorRowsFileUnreadableNotSaved(outlineTitle: String) -> String {
		return String(localized: "label.text.unable-to-read-outline-not-saved-message-\(outlineTitle)",
					  bundle: .module,
					  comment: "Alert Message: Zavala couldn't read the rows of “Outline Title”, so it opened without them. Changes to it won't be saved, so that the unreadable file isn't replaced.")
	}

	static func outlineErrorImagesFileUnreadableCopyKept(outlineTitle: String, copyName: String) -> String {
		return String(localized: "label.text.unable-to-read-outline-images-copy-kept-message-\(outlineTitle)-\(copyName)",
					  bundle: .module,
					  comment: "Alert Message: Zavala couldn't read the images of “Outline Title”, so it opened without them. A copy of the unreadable file was kept as “File Name”.")
	}

	static func outlineErrorImagesFileUnreadableNotSaved(outlineTitle: String) -> String {
		return String(localized: "label.text.unable-to-read-outline-images-not-saved-message-\(outlineTitle)",
					  bundle: .module,
					  comment: "Alert Message: Zavala couldn't read the images of “Outline Title”, so it opened without them. Changes to its images won't be saved, so that the unreadable file isn't replaced.")
	}

}
