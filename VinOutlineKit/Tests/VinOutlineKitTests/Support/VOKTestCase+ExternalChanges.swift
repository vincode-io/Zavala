//
//  VOKTestCase+ExternalChanges.swift
//  VinOutlineKitTests
//
//  Helpers for the PS behaviors about changes made outside the app: another process writing the outline's
//  file. The file is replaced through file coordination, as another process would, so the app is notified
//  the way it is in real use.
//

import Foundation
import Testing
@testable import VinOutlineKit

extension VOKTestCase {

	/// The contents of a rows file for an outline that looks like this, made in a separate account so it
	/// does not touch the outline under test. This is what "another device's version" looks like.
	@MainActor
	func anotherDevicesFile(_ dsl: String) async throws -> Data {
		let (other, otherAccountManager) = try await makeOutline(dsl)
		defer { deleteAccountManager(otherAccountManager) }
		await other.forceSave()
		return try Data(contentsOf: rowsFileURL(for: other))
	}

	/// Replaces the file the way another process does: under file coordination, with no knowledge of this app's presenter.
	func writeAsAnotherDevice(_ data: Data, to url: URL, sourceLocation: SourceLocation = #_sourceLocation) {
		let coordinator = NSFileCoordinator(filePresenter: nil)
		var coordinationError: NSError?
		coordinator.coordinate(writingItemAt: url, options: [], error: &coordinationError) { writeURL in
			do {
				try data.write(to: writeURL)
			} catch {
				Issue.record(error, sourceLocation: sourceLocation)
			}
		}
		if let coordinationError {
			Issue.record(coordinationError, sourceLocation: sourceLocation)
		}
	}

	/// Waits for something that happens in the background, such as a change from elsewhere being picked up.
	/// Returns whether it happened; the timeout is generous so that a slow machine doesn't fail a correct app.
	@MainActor
	func waitUntil(timeout: Duration = .seconds(10), _ condition: @MainActor () -> Bool) async -> Bool {
		let deadline = ContinuousClock.now + timeout
		while ContinuousClock.now < deadline {
			if condition() { return true }
			try? await Task.sleep(for: .milliseconds(100))
		}
		return condition()
	}

	/// Writes the file as another device until the outline shows `title` as its first row. A new outline's file
	/// presenter is registered with the system asynchronously, and a write that lands before that is never reported,
	/// so the first write in a fresh process can go unnoticed. Writing again, as a device that keeps syncing would, fixes that.
	/// Returns whether the outline noticed.
	@MainActor
	func writeAsAnotherDeviceUntilNoticed(_ data: Data, to url: URL, by outline: Outline, firstRowBecomes title: String, attempts: Int = 5) async -> Bool {
		for _ in 0..<attempts {
			writeAsAnotherDevice(data, to: url)
			if await waitUntil(timeout: .seconds(3), { outline.rows.first?.topic?.string == title }) {
				return true
			}
		}
		return false
	}

	/// Proves the outline is being told about changes to its file, so that a test about a change that is *not* applied
	/// can't pass just because the notice never came. Leaves the outline and its file as they were.
	@MainActor
	func confirmChangesAreNoticed(by outline: Outline, at url: URL, probe: Data, probeTitle: String, restore: Data, restoreTitle: String,
								  sourceLocation: SourceLocation = #_sourceLocation) async {
		let noticedProbe = await writeAsAnotherDeviceUntilNoticed(probe, to: url, by: outline, firstRowBecomes: probeTitle)
		#expect(noticedProbe, "Control: the outline was never told that its file changed.", sourceLocation: sourceLocation)
		let noticedRestore = await writeAsAnotherDeviceUntilNoticed(restore, to: url, by: outline, firstRowBecomes: restoreTitle)
		#expect(noticedRestore, "Control: the outline was never told that its file changed back.", sourceLocation: sourceLocation)
	}

}
