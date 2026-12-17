import AppKit
import SwiftUI

@main
struct MakeIcon {
    @MainActor static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let tile = ZStack {
            RoundedRectangle(cornerRadius: 193, style: .continuous)
                .fill(LinearGradient(colors: [.white, Color(white: 0.94)], startPoint: .top, endPoint: .bottom))
                .frame(width: 820, height: 820).shadow(color: .black.opacity(0.22), radius: 15, y: 12)
            FolderMark().frame(width: 730, height: 730)
        }.frame(width: 1024, height: 1024)
        let renderer = ImageRenderer(content: tile)
        for size in [16, 32, 128, 256, 512] {
            for scale in 1...2 {
                renderer.scale = CGFloat(size * scale) / 1024
                let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x.png" : ".png")
                guard let cg = renderer.cgImage,
                      let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
                    throw CocoaError(.fileWriteUnknown)
                }
                try png.write(to: folder.appendingPathComponent(name))
            }
        }
    }
}
