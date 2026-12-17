import SwiftUI
import LibraryKit

struct DetailView: View {
    @ObservedObject var model: DockModel
    let link: ExtensionLink
    private var build: Build { link.build }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 25) {
                header
                if let issue = build.issue {
                    VStack(alignment: .leading, spacing: 14) {
                        Label(tr("需要修复", "Needs attention"), systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.ember).font(.headline)
                        Text(issue.description).font(.system(size: 13)).lineSpacing(4).textSelection(.enabled)
                        Button(tr("重新关联…", "Relink…")) { model.repair(link) }.buttonStyle(ActionButton(primary: true))
                    }.padding(22).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.ember.opacity(0.08), in: RoundedRectangle(cornerRadius: 15))
                } else {
                    dragPanel
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text(tr("加载目录", "Build folder")).font(.system(size: 14, weight: .semibold))
                    HStack(spacing: 11) {
                        Image(systemName: "folder").foregroundStyle(.secondary).font(.system(size: 17))
                        Text(build.folder.abbreviated).font(.system(size: 12.5, design: .monospaced))
                            .lineLimit(3).truncationMode(.middle).lineSpacing(3)
                            .frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
                            .help(build.id)
                    }.padding(14).background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
                    HStack(spacing: 10) {
                        Button { model.copy(build.id) } label: { Label(tr("复制路径", "Copy Path"), systemImage: "doc.on.doc") }
                            .buttonStyle(ActionButton()).keyboardShortcut("c", modifiers: [.command, .shift])
                        Button { NSWorkspace.shared.activateFileViewerSelecting([build.folder]) } label: {
                            Label(tr("在访达中显示", "Show in Finder"), systemImage: "arrow.up.forward.square")
                        }.buttonStyle(ActionButton()).disabled(build.issue == .missingFolder)
                    }
                    if build.isReady {
                        Label(tr("也可在“加载已解压的扩展程序”窗口按 ⇧⌘G，粘贴路径。",
                                 "Or choose Load unpacked, press ⇧⌘G and paste the path."), systemImage: "keyboard")
                            .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Divider()
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "link").font(.system(size: 14)).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(tr("插件库中的软链接", "Library link")).font(.system(size: 13, weight: .medium))
                        Text(link.url.abbreviated).font(.system(size: 12)).foregroundStyle(.secondary)
                            .lineLimit(2).truncationMode(.middle).textSelection(.enabled)
                    }
                    Spacer()
                    Button(tr("重新关联…", "Relink…")) { model.repair(link) }
                        .buttonStyle(.plain).foregroundStyle(Color.ember)
                }
            }.padding(.horizontal, 34).padding(.vertical, 29).frame(maxWidth: 820)
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            BuildIcon(build: build, size: 61)
            VStack(alignment: .leading, spacing: 8) {
                Text(build.manifestVersion == 0 ? link.title : build.name)
                    .font(.system(size: 22, weight: .bold)).lineLimit(2).textSelection(.enabled)
                HStack(spacing: 9) {
                    if build.manifestVersion > 0 {
                        Text("v" + build.version).lineLimit(1)
                        Text("·")
                        Text("Manifest V\(build.manifestVersion)").lineLimit(1)
                    }
                    if build.isReady {
                        Label(tr("检查通过", "Checks passed"), systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Color.leaf).lineLimit(1)
                            .help(tr("检查了清单和主要文件。浏览器兼容性需在加载时确认。", "Manifest and declared file checks passed. Browser compatibility is not tested."))
                    }
                }.font(.system(size: 12.5)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 10)
            Menu {
                Button(tr("打开插件库", "Open Library")) { model.revealLibrary() }
                Button(tr("复制软链接路径", "Copy Link Path")) { model.copy(link.id) }
                Button(tr("重新关联…", "Relink…")) { model.repair(link) }
                Divider()
                Button(tr("移除链接…", "Remove Link…"), role: .destructive) { model.removal = link }
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 20)).frame(width: 32, height: 32)
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel(tr("管理链接", "Manage link"))
        }
    }

    private var dragPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 21) {
                FolderMark().frame(width: 86, height: 86).rotationEffect(.degrees(-6))
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("拖到浏览器扩展页", "Drag to the extensions page")).font(.system(size: 18, weight: .semibold))
                    Text(tr("开启开发者模式后，拖动这张卡片或左侧的扩展，每次加载一个。", "Enable developer mode and drag this card or a sidebar item, one at a time."))
                        .foregroundStyle(.secondary).font(.system(size: 13)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").foregroundStyle(Color.ember).font(.system(size: 18, weight: .semibold))
            }
            .padding(.horizontal, 24).padding(.vertical, 17)
            .background {
                Canvas { context, size in
                    for x in stride(from: 6.0, to: min(155, size.width), by: 11) {
                        for y in stride(from: 7.0, to: size.height, by: 11) {
                            context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)),
                                         with: .color(Color.ember.opacity(0.27 * (1 - x / 155))))
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .modifier(BuildDrag(build: build))
            Divider().opacity(0.65).padding(.horizontal, 19)
            HStack(spacing: 9) {
                Image(systemName: "globe")
                Text("chrome://extensions").font(.system(size: 12.5, design: .monospaced)).textSelection(.enabled)
                Spacer()
                Button { model.copy("chrome://extensions") } label: {
                    Label(tr("复制地址", "Copy URL"), systemImage: "doc.on.doc").font(.system(size: 12, weight: .medium))
                }.buttonStyle(.plain)
            }.padding(.horizontal, 22).frame(height: 43).foregroundStyle(.secondary)
        }
        .background(LinearGradient(colors: [Color.ember.opacity(0.115), .orange.opacity(0.055)],
                                   startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.ember.opacity(0.22), lineWidth: 1).allowsHitTesting(false))
    }
}
