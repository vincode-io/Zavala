//
//  OutlineError.swift
//
//
//  Created by Maurice Parker on 12/7/26.
//

import Foundation

public enum OutlineError: LocalizedError {
	/// The outline's rows file couldn't be read. `copyName` is the copy that was kept of it, if one could be made.
	case rowsFileUnreadable(outlineTitle: String, copyName: String?)
	/// The outline's images file couldn't be read. `copyName` is the copy that was kept of it, if one could be made.
	case imagesFileUnreadable(outlineTitle: String, copyName: String?)

	public var errorDescription: String? {
		switch self {
		case .rowsFileUnreadable(let outlineTitle, let copyName):
			if let copyName {
				return .outlineErrorRowsFileUnreadableCopyKept(outlineTitle: outlineTitle, copyName: copyName)
			} else {
				return .outlineErrorRowsFileUnreadableNotSaved(outlineTitle: outlineTitle)
			}
		case .imagesFileUnreadable(let outlineTitle, let copyName):
			if let copyName {
				return .outlineErrorImagesFileUnreadableCopyKept(outlineTitle: outlineTitle, copyName: copyName)
			} else {
				return .outlineErrorImagesFileUnreadableNotSaved(outlineTitle: outlineTitle)
			}
		}
	}
}
