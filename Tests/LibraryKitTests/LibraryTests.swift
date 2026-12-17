import Foundation
import XCTest
@testable import LibraryKit

final class LibraryTests: XCTestCase {
    let fm = FileManager.default
    var root: URL!
    var library: Library!

    override func setUpWithError() throws {
        root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: root.appendingPathComponent("Shelf"), withIntermediateDirectories: true)
        library = Library(root.appendingPathComponent("Shelf"))
    }
    override func tearDownWithError() throws { try fm.removeItem(at: root) }

    @discardableResult func fixture(_ path: String, _ title: String = "Sample") throws -> URL {
        let dir = root.appendingPathComponent(path, isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let json: [String: Any] = ["name": title, "manifest_version": 3, "version": "1.0",
                                  "background": ["service_worker":"worker.js"]]
        try JSONSerialization.data(withJSONObject: json).write(to: dir.appendingPathComponent("manifest.json"))
        try Data().write(to: dir.appendingPathComponent("worker.js"))
        return dir
    }

    func testDiscovery() throws {
        try fixture("project")
        let prod = try fixture("project/.output/chrome-mv3")
        try fixture("project/.output/firefox-mv3")
        try fixture("project/.output/chrome-mv3-dev")
        try fixture("project/node_modules/demo", "Ignored")
        try fixture("project/.git/demo", "Ignored")
        try fm.createSymbolicLink(at: root.appendingPathComponent("project/loop"), withDestinationURL: root)
        let scan = try Scan.find(in: [root, prod], excluding: library.folder)
        XCTAssertEqual(scan.builds.count, 4, scan.builds.map(\.id).description)
        XCTAssertEqual(scan.suggested(among: []), [prod.resolvingSymlinksInPath().path])
        try library.add(prod)
        XCTAssertTrue(scan.suggested(among: try library.read()).isEmpty)
        XCTAssertTrue(try Scan.find(in: [root], excluding: library.folder, maxFolders: 1).limited)
    }

    func testMissingAndRebuilt() throws {
        let build = try fixture("A")
        try library.add(build)
        try fm.removeItem(at: build.appendingPathComponent("worker.js"))
        XCTAssertEqual(try library.read().first?.build.issue, .missingFiles(["worker.js"]))
        try fm.removeItem(at: build)
        XCTAssertEqual(try library.read().first?.build.issue, .missingFolder)
        try fixture("A")
        XCTAssertTrue(try XCTUnwrap(library.read().first).build.isReady)
    }

    func testCollisionAndRemoval() throws {
        let protected = library.folder.appendingPathComponent("Sample")
        try Data("keep".utf8).write(to: protected)
        let a = try fixture("project/dist")
        let b = try fixture("project/build")
        XCTAssertEqual(try library.add(a).lastPathComponent, "Sample (2)")
        XCTAssertThrowsError(try library.add(a)) { XCTAssertEqual($0 as? LibraryError, .duplicate) }
        let original = try XCTUnwrap(library.read().first)
        try library.relink(original, to: b)
        XCTAssertThrowsError(try library.remove(original))
        let other = try XCTUnwrap(library.read().first)
        XCTAssertEqual(other.build.folder.path, b.resolvingSymlinksInPath().path)
        try library.remove(other)
        XCTAssertTrue(try library.read().isEmpty)
        XCTAssertTrue(Build.inspect(a).isReady && Build.inspect(b).isReady)
        XCTAssertEqual(try Data(contentsOf: protected), Data("keep".utf8))
    }

    func testRelativeAndBrokenLinks() throws {
        let rel = library.folder.appendingPathComponent("中文")
        try fm.createSymbolicLink(atPath: rel.path, withDestinationPath: "../build")
        let broken = try XCTUnwrap(library.read().first)
        XCTAssertEqual(broken.build.issue, .missingFolder)
        try fixture("build")
        XCTAssertTrue(try XCTUnwrap(library.read().first).build.isReady)
        try fm.removeItem(at: rel)
        try Data("safe".utf8).write(to: rel)
        XCTAssertThrowsError(try library.remove(broken))
        XCTAssertThrowsError(try library.relink(broken, to: root.appendingPathComponent("build")))
        XCTAssertEqual(try Data(contentsOf: rel), Data("safe".utf8))
    }

    func testLocalPathsOnly() throws {
        let dir = try fixture("project", "../Outside/例")
        let link = try library.add(dir)
        XCTAssertEqual(link.deletingLastPathComponent().path, library.folder.path)
        try fm.removeItem(at: dir.appendingPathComponent("worker.js"))
        try Data().write(to: root.appendingPathComponent("outside"))
        try fm.createSymbolicLink(atPath: dir.appendingPathComponent("worker.js").path, withDestinationPath: "../outside")
        XCTAssertEqual(Build.inspect(dir).issue, .missingFiles(["worker.js"]))
        XCTAssertThrowsError(try library.add(dir))
    }

    func testBadManifestAndLocale() throws {
        let dir = try fixture("localized")
        let file = dir.appendingPathComponent("manifest.json")
        try Data("{}".utf8).write(to: file)
        XCTAssertEqual(Build.inspect(dir).issue, .invalidManifest)
        let manifest = #"{"name":"__MSG_title__","version":"1","manifest_version":3,"default_locale":"en"}"#
        try Data(manifest.utf8).write(to: file)
        let en = dir.appendingPathComponent("_locales/en")
        try fm.createDirectory(at: en, withIntermediateDirectories: true)
        try Data(#"{"title":{"message":"Reader"}}"#.utf8).write(to: en.appendingPathComponent("messages.json"))
        XCTAssertEqual(Build.inspect(dir).name, "Reader")
    }
}
