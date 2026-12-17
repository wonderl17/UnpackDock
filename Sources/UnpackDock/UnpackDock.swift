import SwiftUI
import LibraryKit

@main
struct UnpackDock: App {
    @StateObject private var model = DockModel()

    var body: some Scene {
        Window("UnpackDock", id: "library") {
            LibraryView(model: model)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    model.refresh()
                }
        }
        .defaultSize(width: 960, height: 620)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(tr("选择插件库…", "Choose Library…")) { model.chooseLibrary() }
                    .keyboardShortcut("o")
                Button(tr("添加扩展…", "Add Extensions…")) { model.chooseProjects() }
                    .keyboardShortcut("n").disabled(model.library == nil || model.reviewing)
                Button(tr("刷新", "Refresh")) { model.refresh() }
                    .keyboardShortcut("r").disabled(model.library == nil)
            }
        }
    }
}
