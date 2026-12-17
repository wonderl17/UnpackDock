import Foundation

public enum Issue: Equatable, Sendable {
    case missingFolder
    case missingManifest
    case invalidManifest
    case missingFiles([String])
}

public struct Build: Identifiable, Sendable {
    public var id: String { folder.path }
    public let folder: URL
    public let name: String
    public let version: String
    public let manifestVersion: Int
    public let icon: URL?
    public let issue: Issue?
    public var isReady: Bool { issue == nil }

    // Prefer production artifacts over source, test, and alternate browser builds.
    var preference: Int {
        let leaf = folder.lastPathComponent.lowercased()
        let parts = folder.path.lowercased().split(separator: "/")
        if parts.contains(where: { $0.contains("backup") || $0.contains("before-git") || $0.contains("archive") }) { return 9 }
        if ["chrome-mv3", "chrome-mv3-prod", "chrome-mv2-prod"].contains(leaf) { return 0 }
        if ["dist", "build", "unpacked"].contains(leaf) { return 1 }
        if leaf.contains("firefox") || leaf.contains("edge-mv") { return 4 }
        if ["-dev", "-test", "-check", "-debug"].contains(where: leaf.contains) { return 6 }
        return 2
    }

    public static func inspect(_ url: URL) -> Build {
        let root = url.standardizedFileURL.resolvingSymlinksInPath()
        func failure(_ issue: Issue) -> Build {
            Build(folder: root, name: root.lastPathComponent, version: "", manifestVersion: 0, icon: nil, issue: issue)
        }
        let fm = FileManager.default
        var directory: ObjCBool = false
        guard root.isFileURL, fm.fileExists(atPath: root.path, isDirectory: &directory), directory.boolValue else {
            return failure(.missingFolder)
        }
        let manifest = root.appendingPathComponent("manifest.json")
        guard fm.fileExists(atPath: manifest.path) else { return failure(.missingManifest) }

        // Treat manifest paths as data. Never open a URL, escape a build, or execute code.
        func localFile(_ path: String) -> URL? {
            let relative = String(path.drop(while: { $0 == "/" }))
            guard !relative.isEmpty, !relative.contains("\0"), !relative.contains("://"),
                  !relative.split(separator: "/").contains("..") else { return nil }
            let file = root.appendingPathComponent(relative).resolvingSymlinksInPath()
            guard file.path.hasPrefix(root.path + "/"),
                  (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { return nil }
            return file
        }
        typealias Object = [String: Any]
        func object(_ path: String) -> Object? {
            guard let file = localFile(path),
                  let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, size <= 2_097_152,
                  let data = try? Data(contentsOf: file) else { return nil }
            return try? JSONSerialization.jsonObject(with: data) as? Object
        }
        guard let json = object("manifest.json"),
              let mv = json["manifest_version"] as? Int, [2, 3].contains(mv),
              let title = json["name"] as? String, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let version = json["version"] as? String, !version.isEmpty else { return failure(.invalidManifest) }

        var name = title
        let locale = json["default_locale"] as? String
        if title.hasPrefix("__MSG_"), title.hasSuffix("__"), title.count > 8, let locale {
            let key = String(title.dropFirst(6).dropLast(2))
            if let values = object("_locales/\(locale)/messages.json"),
               let message = values.first(where: { $0.key.caseInsensitiveCompare(key) == .orderedSame })?.value as? Object,
               let text = message["message"] as? String, !text.isEmpty {
                name = text
            }
        }

        var paths: [String] = []
        func icons(_ item: Any?) -> [String] {
            if let path = item as? String { return [path] }
            guard let sizes = item as? [String: String] else { return [] }
            return sizes.sorted { (Int($0.key) ?? 0) > (Int($1.key) ?? 0) }.map(\.value)
        }
        var iconPaths = icons(json["icons"])
        for section in ["action", "browser_action", "page_action"] {
            if let info = json[section] as? Object {
                iconPaths += icons(info["default_icon"])
                if let popup = info["default_popup"] as? String { paths.append(popup) }
            }
        }
        paths += iconPaths
        if let background = json["background"] as? Object {
            paths += background["scripts"] as? [String] ?? []
        }
        for (section, key) in [("background", "service_worker"), ("background", "page"),
                               ("options_ui", "page"), ("side_panel", "default_path")] {
            if let path = (json[section] as? Object)?[key] as? String { paths.append(path) }
        }
        for script in json["content_scripts"] as? [Object] ?? [] {
            paths += script["js"] as? [String] ?? []
            paths += script["css"] as? [String] ?? []
        }
        for item in json["web_accessible_resources"] as? [Any] ?? [] {
            if let path = item as? String { paths.append(path) }
            if let list = (item as? Object)?["resources"] as? [String] { paths += list }
        }
        if let overrides = json["chrome_url_overrides"] as? [String: String] { paths += overrides.values }
        if let rules = (json["declarative_net_request"] as? Object)?["rule_resources"] as? [Object] {
            paths += rules.compactMap { $0["path"] as? String }
        }
        paths += ["options_page", "devtools_page"].compactMap { json[$0] as? String }
        if let locale { paths.append("_locales/\(locale)/messages.json") }
        let missing = Set(paths).filter { path in
            guard !path.isEmpty, !path.contains("*"), !path.contains("://") else { return false }
            let file = String(path.prefix { $0 != "?" && $0 != "#" })
            return !file.isEmpty && localFile(file) == nil
        }.sorted()
        let icon = iconPaths.lazy.compactMap(localFile).first { ["png", "jpg", "jpeg"].contains($0.pathExtension.lowercased()) }
        return Build(folder: root, name: name, version: version, manifestVersion: mv,
                     icon: icon, issue: missing.isEmpty ? nil : .missingFiles(missing))
    }
}
