#!/usr/bin/swift

// This script is meant to be called from an Xcode run script build phase.
// It verifies there are no build settings embedded in the Xcode project,
// as it is preferable to have build settings specified in .xcconfig files.
//
// It reads the JSON project format (project.xcproj, Xcode 27.2 and later).
// In that format inline build settings can only live in a "build-settings"
// dictionary on the project or on a target. Configurations themselves only
// reference xcconfig files.
//
// How to use:
// Add a Run Script build phase to one of your targets with this as the script:
//
//   xcrun -sdk macosx swift tools/VerifyNoBS.swift --xcode ${PROJECT_DIR}/${PROJECT_NAME}.xcodeproj
//
// The path may point at the .xcodeproj bundle or directly at project.xcproj.
// For compatibility with older build phases, a path to project.pbxproj is
// redirected to the sibling project.xcproj when the .pbxproj no longer exists.

import Darwin
import Foundation

/// A message with its file name and location
struct LocatedMessage {
    let message: String
    let fileURL: URL
    let line: Int?
}

/// Utility to process the xcproj file
struct BuildSettingsVerifier {

    enum ProcessResult {
        case foundBuildSettings([LocatedMessage])
        case error(String)
        case success
    }

    /// Mode to run the utility in. Mode defines the output format
    enum Mode {
        /// Write errors to stderr
        case cmd
        /// Write errors to stdout in a format that is picked up by Xcode
        case xcode
    }

    /// Settings that are allowed to remain in the project file.
    /// Matched against the setting name with any `[condition]` suffix removed.
    static let allowedSettings: Set<String> = ["CODE_SIGN_IDENTITY"]

    /// The mode to run in
    let mode: Mode

    /// The absolute file URL to the xcproj file
    let projURL: URL

    /// Reports an error either to stderr or to stdout, depending on the mode
    func reportError(message: String, fileURL: URL? = nil, line: Int? = nil) {
        switch mode {
        case .cmd:
            FileHandle.standardError.write(Data("\(message)\n".utf8))
        case .xcode:
            var messageParts = [String]()
            if let fileURL {
                messageParts.append("\(fileURL.path):")
            }
            if let line {
                messageParts.append("\(line): ")
            }
            messageParts.append("error: \(message)")
            print(messageParts.joined())
        }
    }

    /// Inspect the xcproj file for non-empty build-settings dictionaries
    func processProject() -> ProcessResult {
        let startTime = Date.now

        guard let data = try? Data(contentsOf: projURL),
              let text = String(data: data, encoding: .utf8) else {
            return .error("Failed to read project contents from \(projURL.path)")
        }

        // The JSON project format allows trailing commas, so parse it as JSON5.
        let root: [String: Any]
        do {
            guard let object = try JSONSerialization.jsonObject(with: data, options: [.json5Allowed]) as? [String: Any] else {
                return .error("Project file root is not a JSON object")
            }
            root = object
        } catch {
            return .error("Failed to parse project file: \(error.localizedDescription)")
        }

        let lines = text.components(separatedBy: .newlines)
        var lineFinder = SettingLineFinder(lines: lines)
        var locatedMessages = [LocatedMessage]()

        func check(_ owner: [String: Any], ownerDescription: String) {
            guard let settings = owner["build-settings"] as? [String: Any] else { return }
            for key in settings.keys.sorted() {
                let baseName = String(key.prefix { $0 != "[" })
                if Self.allowedSettings.contains(baseName) {
                    continue
                }
                let value = Self.describe(settings[key])
                let message: String
                switch mode {
                case .cmd:
                    message = "    \(ownerDescription): \(key) = \(value)"
                case .xcode:
                    message = "Setting '\(key) = \(value)' in \(ownerDescription) should be in an xcconfig file"
                }
                locatedMessages.append(LocatedMessage(message: message, fileURL: projURL, line: lineFinder.nextLine(forKey: key)))
            }
        }

        // Targets are written before the project-level build settings in the file,
        // so check them first to keep line lookups in document order.
        if let targets = root["targets"] as? [[String: Any]] {
            for target in targets {
                let name = target["name"] as? String ?? "unnamed target"
                check(target, ownerDescription: "target '\(name)'")
            }
        }
        check(root, ownerDescription: "project")

        let timeInterval = Date.now.timeIntervalSince(startTime)
        print("Process took \(timeInterval.formatted(.number.precision(.fractionLength(3)))) seconds")

        if locatedMessages.isEmpty {
            return .success
        }
        return .foundBuildSettings(locatedMessages)
    }

    func verify() -> Int32 {
        print("Verifying there are no build settings in \(projURL.path)...")

        switch processProject() {
        case .error(let description):
            reportError(message: "Error verifying build settings: \(description)")
            return EXIT_FAILURE
        case .foundBuildSettings(let locatedMessages):
            reportError(message: "Found build settings in project file")
            for msg in locatedMessages {
                reportError(message: msg.message, fileURL: msg.fileURL, line: msg.line)
            }
            return EXIT_FAILURE
        case .success:
            print("No build settings found in project file")
            return EXIT_SUCCESS
        }
    }

    /// Renders a build setting value, which is either a string or an array of strings
    static func describe(_ value: Any?) -> String {
        switch value {
        case let string as String:
            return string
        case let array as [Any]:
            return array.map { "\($0)" }.joined(separator: " ")
        case let other?:
            return "\(other)"
        case nil:
            return ""
        }
    }
}

/// Finds the line numbers of build setting keys, consuming matches in document order
/// so that the same key appearing in several targets maps to distinct lines.
struct SettingLineFinder {
    let lines: [String]
    private var searchStart = [String: Int]()

    init(lines: [String]) {
        self.lines = lines
    }

    /// Returns the 1-based line number of the next `"key":` occurrence, if any
    mutating func nextLine(forKey key: String) -> Int? {
        let needle = "\"\(key)\""
        let start = searchStart[key] ?? 0
        guard start < lines.count else { return nil }
        for index in start..<lines.count where lines[index].contains(needle) {
            searchStart[key] = index + 1
            return index + 1
        }
        return nil
    }
}

/// Resolves the path argument to the project.xcproj file
func resolveProjectURL(_ path: String) -> URL {
    let url = URL(filePath: path)
    let fileManager = FileManager.default

    if url.pathExtension == "xcodeproj" {
        return url.appending(path: "project.xcproj")
    }

    if url.lastPathComponent == "project.pbxproj", !fileManager.fileExists(atPath: url.path) {
        return url.deletingLastPathComponent().appending(path: "project.xcproj")
    }

    return url
}

var commandLineArgs = Array(CommandLine.arguments.dropFirst())

guard let projectPath = commandLineArgs.popLast() else {
    print("Usage: \(#file) [--xcode] /path/to/Project.xcodeproj[/project.xcproj]")
    exit(EXIT_FAILURE)
}

let mode: BuildSettingsVerifier.Mode = commandLineArgs.contains("--xcode") ? .xcode : .cmd
let verifier = BuildSettingsVerifier(mode: mode, projURL: resolveProjectURL(projectPath))
exit(verifier.verify())
