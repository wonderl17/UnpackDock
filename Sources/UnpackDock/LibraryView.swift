import SwiftUI
import LibraryKit

struct LibraryView: View {
    @ObservedObject var model: DockModel
    @State private var dropping = false

    var body: some View {
        Group {
            if model.library != nil {
                HStack(spacing: 0) {
                    sidebar.frame(width: 285).background(Color.primary.opacity(0.034))
                    Divider()
                    Group {
                        if let link = model.current {
                            DetailView(model: model, link: link).id(link.id)
                        } else if let problem = model.libraryError {
                            emptyState(tr("无法访问插件库", "Library unavailable"), problem,
                                       tr("重新选择文件夹", "Choose Folder"), model.chooseLibrary)
                        } else if !model.links.isEmpty {
                            emptyState(tr("没有匹配项", "No matches"), tr("试试其他名称或路径。", "Try another name or path."),
                                       tr("清除筛选", "Clear Filters")) {
                                model.search = ""
                                model.problemsOnly = false
                            }
                        } else {
                            emptyState(tr("添加第一个扩展", "Add your first extension"),
                                       tr("拖入项目或构建文件夹，确认后创建软链接。", "Drop a project or build folder here to review it before linking."),
                                       tr("选择项目…", "Choose Projects…"), model.chooseProjects)
                        }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .dropDestination(for: URL.self) { urls, _ in
                    let folders = urls.filter { $0.isFileURL && (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
                    guard !folders.isEmpty, model.libraryError == nil else { return false }
                    if folders.allSatisfy({ model.known.contains($0.resolvingSymlinksInPath().path) }) { return false }
                    model.scan(folders)
                    return true
                } isTargeted: { dropping = $0 }
            } else {
                emptyState("UnpackDock",
                           tr("选择一个专门存放扩展软链接的文件夹。已有的链接会直接显示，也可以从空文件夹开始。", "Choose a dedicated folder for your extension links. Start with an empty folder or use your existing symlinks."),
                           tr("选择插件库…", "Choose Library…"), model.chooseLibrary)
            }
        }
        .frame(minWidth: 850, minHeight: 570)
        .background(Color(nsColor: .textBackgroundColor))
        .tint(.ember)
        .overlay {
            if dropping {
                RoundedRectangle(cornerRadius: 15).strokeBorder(Color.ember, style: StrokeStyle(lineWidth: 2, dash: [8, 4]))
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 15))
                    .overlay { Label(tr("松开以扫描项目", "Drop to scan"), systemImage: "folder.badge.plus").font(.title2.bold()) }
                    .padding(12).allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottom) {
            if let message = model.feedback {
                Label(message, systemImage: "checkmark.circle.fill").font(.system(size: 13, weight: .medium))
                    .padding(.vertical, 9).padding(.horizontal, 14).background(.regularMaterial, in: Capsule())
                    .shadow(color: .black.opacity(0.1), radius: 6, y: 2).padding(.bottom, 20).allowsHitTesting(false)
            }
        }
        .sheet(isPresented: $model.reviewing, onDismiss: model.cancelScan) { ReviewView(model: model) }
        .alert(tr("操作未完成", "Action incomplete"), isPresented: Binding(
            get: { model.errorText != nil }, set: { if !$0 { model.errorText = nil } })
        ) { Button(tr("好", "OK")) {} } message: { Text(model.errorText ?? "") }
        .alert(tr("移除软链接？", "Remove link?"), isPresented: Binding(
            get: { model.removal != nil }, set: { if !$0 { model.removal = nil } }),
               presenting: model.removal) { item in
            Button(tr("取消", "Cancel"), role: .cancel) {}
            Button(tr("移除链接", "Remove Link"), role: .destructive) { model.remove(item) }
        } message: { item in
            Text(tr("只移除「\(item.title)」的软链接，原文件夹及其内容会保留。",
                    "Only the link “\(item.title)” will be removed. Its target folder and files will be kept."))
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: model.chooseLibrary) {
                    HStack(spacing: 9) {
                        FolderMark().frame(width: 33, height: 33)
                        Text(model.library?.folder.lastPathComponent ?? "").font(.system(size: 16, weight: .semibold)).lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).help(tr("切换插件库", "Switch library"))
                Spacer()
                SmallButton("arrow.clockwise", tr("刷新  ⌘R", "Refresh  ⌘R")) { model.refresh(); model.notify(tr("已刷新", "Refreshed")) }
            }.padding(.horizontal, 17).padding(.top, 17)
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField(tr("搜索名称或路径", "Search name or path"), text: $model.search).textFieldStyle(.plain)
                if !model.search.isEmpty {
                    Button { model.search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                        .buttonStyle(.plain).accessibilityLabel(tr("清除", "Clear"))
                }
            }.padding(.horizontal, 10).frame(height: 32)
                .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 9))
                .padding(.horizontal, 17).padding(.top, 17)
            HStack {
                Text(model.problemsOnly ? tr("待修复", "Needs attention") : tr("本地扩展", "Local extensions"))
                Text("\(model.visible.count)").monospacedDigit()
                Spacer()
                let failures = model.links.filter { !$0.build.isReady }.count
                if failures > 0 {
                    Button { model.problemsOnly.toggle() } label: {
                        Label(model.problemsOnly ? tr("显示全部", "Show all") : tr("\(failures) 个异常", "\(failures) issues"),
                              systemImage: model.problemsOnly ? "line.3.horizontal.decrease.circle.fill" : "exclamationmark.triangle")
                    }.buttonStyle(.plain).foregroundStyle(Color.ember)
                }
            }.font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                .padding(.horizontal, 21).padding(.top, 21).padding(.bottom, 9)
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(model.visible) { item in
                        LibraryRow(item: item, selected: item.id == model.current?.id) { model.selection = item.id }
                            .modifier(BuildDrag(build: item.build))
                            .contextMenu {
                                Button(tr("复制加载路径", "Copy Build Path")) { model.copy(item.build.id) }
                                Button(tr("重新关联…", "Relink…")) { model.repair(item) }
                                Divider()
                                Button(tr("移除链接…", "Remove Link…"), role: .destructive) { model.removal = item }
                            }
                    }
                }.padding(.horizontal, 10)
            }
            HStack(spacing: 9) {
                Button(action: model.chooseProjects) {
                    Label(tr("添加扩展", "Add Extensions"), systemImage: "plus").frame(maxWidth: .infinity)
                }.buttonStyle(ActionButton(primary: true)).disabled(model.libraryError != nil)
                SmallButton("folder", tr("在访达中打开插件库", "Open library in Finder"), action: model.revealLibrary)
                    .disabled(model.libraryError != nil)
            }.padding(17)
        }
    }

    private func emptyState(_ title: String, _ message: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        VStack(spacing: 16) {
            FolderMark().frame(width: 92, height: 92)
            Text(title).font(.system(size: 24, weight: .bold))
            Text(message).font(.system(size: 14)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .lineSpacing(4).frame(maxWidth: 360)
            Button(label, action: action).buttonStyle(ActionButton(primary: true)).padding(.top, 6)
        }.padding(34).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct LibraryRow: View {
    let item: ExtensionLink
    let selected: Bool
    let select: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: select) {
            HStack(spacing: 11) {
                BuildIcon(build: item.build, size: 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                    Text(item.build.isReady ? "v" + item.build.version : tr("需要修复", "Needs attention"))
                        .font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                if item.build.isReady {
                    Circle().fill(Color.leaf).frame(width: 7, height: 7).accessibilityLabel(tr("检查通过", "Checks passed"))
                } else {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.ember)
                }
            }.padding(.horizontal, 12).frame(height: 58).contentShape(Rectangle())
                .background(selected ? Color.ember.opacity(0.13) : Color.primary.opacity(hovering ? 0.04 : 0),
                            in: RoundedRectangle(cornerRadius: 11))
        }.buttonStyle(.plain).onHover { hovering = $0 }.help(item.build.folder.abbreviated)
    }
}
