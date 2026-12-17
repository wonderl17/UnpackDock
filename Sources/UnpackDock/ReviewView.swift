import SwiftUI
import LibraryKit

struct ReviewView: View {
    @ObservedObject var model: DockModel

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text(tr("添加到插件库", "Add to Library")).font(.title2.bold())
            if let result = model.result {
                Text(tr("同名扩展默认选中一个版本。确认后会在插件库中创建软链接。", "One build per name is suggested. Adding creates symlinks only."))
                    .foregroundStyle(.secondary)
                if result.limited || result.skipped > 0 {
                    Label(tr("部分目录无法读取或超过扫描范围。可以选择更具体的文件夹重试。", "Some folders were skipped or out of range. Try a narrower folder."),
                          systemImage: "info.circle").foregroundStyle(.secondary).font(.callout)
                }
                if result.builds.isEmpty {
                    ContentUnavailableView(tr("没有找到扩展", "No extensions found"), systemImage: "folder.badge.questionmark",
                                           description: Text(tr("请先构建项目，或选择含有扩展清单的目录。", "Build the project or select a folder with an extension manifest.")))
                } else {
                    let known = model.known
                    let counts = Dictionary(grouping: result.builds, by: { $0.name.lowercased() }).mapValues(\.count)
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(result.builds) { build in
                                candidate(build, exists: known.contains(build.id), variants: counts[build.name.lowercased()] ?? 1)
                                Divider()
                            }
                        }
                    }
                }
            } else {
                ProgressView(tr("正在查找构建目录…", "Scanning build folders…"))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack {
                if let result = model.result {
                    Button(tr("恢复推荐", "Reset Selection")) { model.checked = result.suggested(among: model.links) }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                }
                Spacer()
                Button(tr("取消", "Cancel"), action: model.cancelScan).keyboardShortcut(.cancelAction)
                Button(tr("添加 \(model.checked.count) 项", "Add \(model.checked.count)"), action: model.addSelection)
                    .keyboardShortcut(.defaultAction).disabled(model.checked.isEmpty)
            }
        }
        .padding(24).frame(width: 650, height: 470).background(Color(nsColor: .windowBackgroundColor)).tint(.ember)
    }

    private func candidate(_ build: Build, exists: Bool, variants: Int) -> some View {
        HStack(spacing: 12) {
            Toggle(build.name, isOn: Binding(get: { model.checked.contains(build.id) && !exists }, set: { value in
                if value { model.checked.insert(build.id) } else { model.checked.remove(build.id) }
            })).toggleStyle(.checkbox).labelsHidden().disabled(exists || !build.isReady)
            BuildIcon(build: build, size: 31)
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(build.name).fontWeight(.medium).lineLimit(1)
                    Text("v" + build.version).foregroundStyle(.secondary).lineLimit(1)
                    Spacer()
                    if exists { Text(tr("已添加", "Linked")).foregroundStyle(Color.leaf) }
                    else if variants > 1 { Text(tr("\(variants) 个同名构建", "\(variants) builds")).foregroundStyle(.secondary) }
                }
                Text(build.folder.abbreviated).lineLimit(2).truncationMode(.middle)
                    .font(.system(size: 11.5, design: .monospaced)).foregroundStyle(.secondary).help(build.id)
                if let issue = build.issue {
                    Text(issue.description).font(.caption).foregroundStyle(Color.ember).lineLimit(3).help(issue.description)
                }
            }
        }.padding(.vertical, 12).padding(.horizontal, 3)
    }
}
