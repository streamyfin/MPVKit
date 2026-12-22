import Foundation

// Streamyfin's additions to the upstream build. main.swift stays the upstream file plus the lines
// that call into this one, so following a new upstream tag stays a plain merge. See STREAMYFIN.md.

/// Fuses every built library into the single MPVKit.xcframework that the app links.
struct BuildCombinedFramework {
    func build() throws {
        // Build.performCommand moved the working directory into dist/, the script lives at the root.
        let projectRoot = URL.currentDirectory.deletingLastPathComponent()
        let script = projectRoot + "Sources/BuildScripts/create-combined-framework.sh"
        // A missing script used to be skipped with a warning, which published a build without the
        // framework the app needs. Fail the build instead.
        guard FileManager.default.fileExists(atPath: script.path) else {
            throw NSError(domain: "\(script.path) not found, cannot create MPVKit.xcframework", code: 1)
        }
        try Utility.launch(path: "/bin/bash", arguments: [script.path], currentDirectoryURL: projectRoot)
    }
}
