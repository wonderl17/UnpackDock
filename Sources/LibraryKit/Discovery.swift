import Foundation

public struct Scan: Sendable {
    public var builds: [Build] = []
    public var skipped = 0
    public var limited = false
    public init() {}

    private static let ignore: Set<String> = [
        "node_modules", "bower_components", "vendor", "venv", "site-packages", "__pycache__",
        "coverage", "DerivedData", "target", "Pods", "Library", "Cache", "Caches",
        "User Data", "Code Cache", "IndexedDB", "Local Storage", "Session Storage",
        "Profile Data", "Service Worker", "chromium_headless_shell", "PrivacySandboxAttestationsPreloaded"
    ]

    public static func find(in inputs: [URL], excluding library: URL, maxFolders: Int = 12_000) throws -> Scan {
        var result = Scan()
        var seen = Set<String>()
        let blocked = library.standardizedFileURL.resolvingSymlinksInPath().path
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey]
        var stack = inputs.filter(\.isFileURL).map { ($0.standardizedFileURL.resolvingSymlinksInPath(), 0) }
        while let (dir, depth) = stack.popLast() {
            try Task.checkCancellation()
            let path = dir.standardizedFileURL.path
            guard path != blocked, seen.insert(path).inserted else { continue }
            if seen.count > maxFolders { result.limited = true; break }
            let children: [URL]
            do {
                children = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: Array(keys))
            } catch { result.skipped += 1; continue }
            if children.contains(where: { $0.lastPathComponent == "manifest.json" }) {
                let build = Build.inspect(dir)
                if build.manifestVersion > 0 { result.builds.append(build) }
            }
            for item in children {
                let name = item.lastPathComponent
                guard (!name.hasPrefix(".") || name == ".output"),
                      !ignore.contains(name), !name.hasPrefix("Profile "),
                      let info = try? item.resourceValues(forKeys: keys),
                      info.isSymbolicLink != true, info.isDirectory == true, info.isPackage != true else { continue }
                guard depth < 8 else { result.limited = true; continue }
                stack.append((item, depth + 1))
            }
        }
        result.builds.sort {
            if $0.name != $1.name { return $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            if $0.preference != $1.preference { return $0.preference < $1.preference }
            return $0.id < $1.id
        }
        return result
    }

    // Suggest just one build per name. Other variants remain selectable in the review sheet.
    public func suggested(among links: [ExtensionLink]) -> Set<String> {
        var names = Set(links.map { $0.build.name.lowercased() })
        let paths = Set(links.map { $0.build.id })
        var chosen = Set<String>()
        for build in builds where build.isReady && !paths.contains(build.id) {
            if names.insert(build.name.lowercased()).inserted { chosen.insert(build.id) }
        }
        return chosen
    }
}
