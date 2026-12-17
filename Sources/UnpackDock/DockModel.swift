import AppKit
import LibraryKit
import SwiftUI

extension Issue {
    var description: String {
        switch self {
        case .missingFolder: return tr("链接指向的目录不存在，或暂时无法访问。", "The linked folder is missing or unavailable.")
        case .missingManifest: return tr("目录中没有 manifest.json。请重新构建或关联正确的目录。", "No manifest.json here. Rebuild the project or choose another folder.")
        case .invalidManifest: return tr("无法解析扩展清单，请检查名称、版本和清单格式。", "Check the extension name, version and manifest format.")
        case .missingFiles(let paths):
            return tr("缺少清单中声明的文件", "Missing declared files") + "\n" + paths.prefix(4).joined(separator: "\n") + (paths.count > 4 ? "\n…" : "")
        }
    }
}

extension URL {
    var abbreviated: String { (path as NSString).abbreviatingWithTildeInPath }
}

func describe(_ error: Error) -> String {
    switch error as? LibraryError {
    case .duplicate: return tr("这个目录已经在插件库中。", "This folder is already linked.")
    case .notReady: return tr("请选择包含有效 manifest.json 和构建文件的文件夹。", "Choose a built folder containing a valid manifest.json and its files.")
    case .changed: return tr("原链接已变更。请刷新后重试。", "The link changed. Refresh and try again.")
    case .invalidLocation: return tr("插件库与扩展目录不能互相包含。", "Keep the library and build folders separate.")
    case nil: return error.localizedDescription
    }
}

@MainActor
final class DockModel: ObservableObject {
    @Published var library: Library?
    @Published var links = [ExtensionLink]()
    @Published var selection: String?
    @Published var search = ""
    @Published var problemsOnly = false
    @Published var libraryError: String?
    @Published var errorText: String?
    @Published var feedback: String?
    @Published var reviewing = false
    @Published var result: Scan?
    @Published var checked = Set<String>()
    @Published var removal: ExtensionLink?
    private var worker: Task<Scan, Error>?
    private var reviewTask: Task<Void, Never>?
    private var feedbackTask: Task<Void, Never>?
    private let key = "LibraryFolder"

    init(folder: URL? = nil) {
        if let folder {
            library = Library(folder)
        } else if let i = CommandLine.arguments.firstIndex(of: "--library"),
                  CommandLine.arguments.indices.contains(i + 1), CommandLine.arguments[i + 1].hasPrefix("/") {
            let path = CommandLine.arguments[i + 1]
            library = Library(URL(fileURLWithPath: path, isDirectory: true))
            UserDefaults.standard.set(path, forKey: key)
        } else if let path = UserDefaults.standard.string(forKey: key), path.hasPrefix("/") {
            library = Library(URL(fileURLWithPath: path, isDirectory: true))
        }
        refresh()
    }

    var visible: [ExtensionLink] {
        let keyword = search.trimmingCharacters(in: .whitespaces)
        return links.filter {
            (!problemsOnly || !$0.build.isReady) &&
            (keyword.isEmpty || [$0.title, $0.build.name, $0.build.id].contains { $0.localizedCaseInsensitiveContains(keyword) })
        }
    }
    var current: ExtensionLink? { visible.first(where: { $0.id == selection }) ?? visible.first }
    var known: Set<String> { Set(links.map { $0.build.id }) }

    func refresh(select: String? = nil) {
        guard let library else { return }
        do {
            links = try library.read()
            libraryError = nil
            if let select { selection = select }
            if !links.contains(where: { $0.id == selection }) { selection = links.first?.id }
            if !links.contains(where: { !$0.build.isReady }) { problemsOnly = false }
        } catch {
            links = []
            libraryError = describe(error)
        }
    }

    private func panel(_ title: String, _ button: String, multiple: Bool = false) -> NSOpenPanel {
        let p = NSOpenPanel()
        p.message = title
        p.prompt = button
        p.canChooseDirectories = true
        p.canChooseFiles = false
        p.allowsMultipleSelection = multiple
        p.resolvesAliases = true
        return p
    }

    func chooseLibrary() {
        guard !reviewing else { return }
        let picker = panel(tr("选择或新建专门存放扩展软链接的文件夹。", "Choose or create a dedicated folder for your extension links."),
                           tr("使用此文件夹", "Use Folder"))
        picker.canCreateDirectories = true
        if picker.runModal() == .OK, let folder = picker.url {
            library = Library(folder)
            UserDefaults.standard.set(folder.path, forKey: key)
            search = ""
            problemsOnly = false
            refresh()
        }
    }

    func revealLibrary() {
        guard let library else { return }
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: library.folder.path)
    }

    func chooseProjects() {
        guard !reviewing, libraryError == nil else { return }
        let picker = panel(tr("选择一个或多个项目目录，扫描后可勾选要添加的版本。", "Select projects or build folders. You can review the results before adding links."),
                           tr("扫描", "Scan"), multiple: true)
        picker.directoryURL = library?.folder.deletingLastPathComponent()
        if picker.runModal() == .OK { scan(picker.urls) }
    }

    func scan(_ urls: [URL]) {
        guard let library, libraryError == nil, !reviewing else { return }
        result = nil
        checked = []
        reviewing = true
        let work = Task.detached(priority: .userInitiated) { try Scan.find(in: urls, excluding: library.folder) }
        worker = work
        reviewTask = Task {
            do {
                let scan = try await work.value
                try Task.checkCancellation()
                checked = scan.suggested(among: links)
                result = scan
            } catch is CancellationError {
                return
            } catch {
                reviewing = false
                errorText = describe(error)
            }
        }
    }

    func cancelScan() {
        reviewTask?.cancel()
        worker?.cancel()
        reviewing = false
    }

    func addSelection() {
        guard let library, let result else { return }
        let builds = result.builds.filter { checked.contains($0.id) }
        var errors = [String]()
        var added = [URL]()
        for build in builds {
            do { added.append(try library.add(build.folder)) }
            catch { errors.append(build.name + " · " + describe(error)) }
        }
        reviewing = false
        search = ""
        problemsOnly = false
        refresh(select: added.first?.path)
        if !errors.isEmpty { errorText = errors.joined(separator: "\n") }
        if !added.isEmpty { notify(tr("已添加 \(added.count) 个链接", "Added \(added.count) link(s)")) }
    }

    func repair(_ item: ExtensionLink) {
        guard let library else { return }
        let picker = panel(tr("为「\(item.title)」选择包含 manifest.json 的构建目录。只更改软链接。", "Choose a build folder with manifest.json for “\(item.title)”. Only the link will change."),
                           tr("重新关联", "Relink"))
        picker.directoryURL = item.build.folder.deletingLastPathComponent()
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            try library.relink(item, to: url)
            search = ""
            problemsOnly = false
            notify(tr("已更新链接", "Link updated"))
        } catch { errorText = describe(error) }
        refresh(select: item.id)
    }

    func remove(_ item: ExtensionLink) {
        guard let library else { return }
        do {
            try library.remove(item)
            notify(tr("已移除链接", "Link removed"))
        } catch { errorText = describe(error) }
        refresh()
    }

    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        notify(tr("已复制到剪贴板", "Copied to clipboard"))
    }

    func notify(_ message: String) {
        feedbackTask?.cancel()
        feedback = message
        feedbackTask = Task {
            do { try await Task.sleep(for: .seconds(2)); feedback = nil } catch {}
        }
    }
}
