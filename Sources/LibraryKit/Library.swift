import Foundation
import Darwin

public struct ExtensionLink: Identifiable, Sendable {
    public var id: String { url.path }
    public var title: String { url.lastPathComponent }
    public let url: URL
    public let build: Build
    fileprivate let destination: String
}

public enum LibraryError: Error, Equatable {
    case notReady, duplicate, changed, invalidLocation
}

public struct Library: Sendable {
    public let folder: URL
    public init(_ url: URL) { folder = url.standardizedFileURL.resolvingSymlinksInPath() }

    private var fm: FileManager { .default }

    public func read() throws -> [ExtensionLink] {
        guard folder.isFileURL else { throw LibraryError.invalidLocation }
        return try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
            .compactMap { file -> ExtensionLink? in
                guard let raw = try? fm.destinationOfSymbolicLink(atPath: file.path) else { return nil }
                let url = URL(fileURLWithPath: raw, relativeTo: URL(fileURLWithPath: folder.path, isDirectory: true))
                return ExtensionLink(url: file, build: .inspect(url.absoluteURL), destination: raw)
            }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    private func validate(_ item: ExtensionLink) throws {
        guard item.url.deletingLastPathComponent().standardizedFileURL.path == folder.path,
              (try? fm.destinationOfSymbolicLink(atPath: item.id)) == item.destination else { throw LibraryError.changed }
    }

    private func verified(_ url: URL, existing: Set<String>) throws -> Build {
        let build = Build.inspect(url)
        guard build.isReady else { throw LibraryError.notReady }
        guard build.id != folder.path, !folder.path.hasPrefix(build.id + "/"), !build.id.hasPrefix(folder.path + "/") else { throw LibraryError.invalidLocation }
        guard !existing.contains(build.id) else { throw LibraryError.duplicate }
        return build
    }

    @discardableResult
    public func add(_ url: URL) throws -> URL {
        let build = try verified(url, existing: Set(try read().map { $0.build.id }))
        let unsafe = CharacterSet.controlCharacters.union(.init(charactersIn: "/:"))
        let clean = build.name.components(separatedBy: unsafe).joined(separator: "-")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.init(charactersIn: ".")))
        var name = ""
        for char in clean {
            if name.utf8.count + char.utf8.count > 200 { break }
            name.append(char)
        }
        if name.isEmpty { name = "Extension" }
        for number in 1...1000 {
            let link = folder.appendingPathComponent(number == 1 ? name : "\(name) (\(number))")
            // symlink(2) creates the link exclusively, even if an existing link is dangling.
            if symlink(build.id, link.path) == 0 { return link }
            let code = errno
            if code != EEXIST { throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO) }
        }
        throw CocoaError(.fileWriteFileExists)
    }

    public func relink(_ item: ExtensionLink, to newTarget: URL) throws {
        try validate(item)
        let build = try verified(newTarget, existing: Set(try read().filter { $0.id != item.id }.map { $0.build.id }))
        let temp = folder.appendingPathComponent(".unpackdock-" + UUID().uuidString)
        try fm.createSymbolicLink(atPath: temp.path, withDestinationPath: build.id)
        defer { _ = unlink(temp.path) }
        try validate(item)
        guard rename(temp.path, item.id) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }

    public func remove(_ item: ExtensionLink) throws {
        try validate(item)
        // Never recurse into a folder or its target.
        guard unlink(item.id) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }
}
