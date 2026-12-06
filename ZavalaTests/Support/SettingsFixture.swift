//
//  SettingsFixture.swift
//  ZavalaTests
//
//  Puts the app's settings back to a fresh install between tests. The settings that sync through iCloud live in
//  the test host's own throwaway store (see AppDefaults.syncedStore), so nothing here touches the real ones.
//

import Foundation
@testable import Zavala

@MainActor
enum SettingsFixture {

	/// A fresh install: nothing set by the user, the defaults registered, and the first-launch upgrades run
	/// (they are what turn spell checking, auto-correct, and automatic links on).
	static func freshInstall() {
		UserDefaults(suiteName: TestHost.defaultsSuiteName)!.removePersistentDomain(forName: TestHost.defaultsSuiteName)
		AppDefaults.registerDefaults()
	}

}
