//
//  ManagedResourceFile+UnreadableCopy.swift
//
//
//  Created by Maurice Parker on 12/7/26.
//

import CryptoKit
import Foundation
import OSLog
import VinUtility

extension ManagedResourceFile {

	/// Writes the bytes of a file that couldn't be read next to it, so that saving over the file doesn't lose them.
	/// The name includes a hash of the bytes, so opening the same unreadable file again doesn't make another copy.
	/// Returns where the copy is, or nil if it couldn't be written.
	func keepUnreadableCopy(of data: Data) -> URL? {
		guard let fileURL = presentedItemURL else { return nil }

		let hash = SHA256.hash(data: data).prefix(8).map { byte in
			let hex = String(byte, radix: 16)
			return byte < 16 ? "0\(hex)" : hex
		}.joined()

		let name = "\(fileURL.deletingPathExtension().lastPathComponent)-unreadable-\(hash).plist"
		let copyURL = fileURL.deletingLastPathComponent().appending(path: name)

		guard !FileManager.default.fileExists(atPath: copyURL.path(percentEncoded: false)) else {
			return copyURL
		}

		do {
			try data.write(to: copyURL, options: .atomic)
			return copyURL
		} catch {
			logger.error("Unable to keep a copy of an unreadable file: \(error.localizedDescription, privacy: .public)")
			return nil
		}
	}

}

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier!, category: "VinOutlineKit")
