import SwiftUI
import ImageIO
import LibraryKit

struct BuildIcon: View {
    var build: Build
    var size: CGFloat = 36

    private var image: CGImage? {
        guard let icon = build.icon,
              let source = CGImageSourceCreateWithURL(icon as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(size * 2),
            kCGImageSourceCreateThumbnailWithTransform: true
        ] as CFDictionary)
    }

    var body: some View {
        let palette: [Color] = [.indigo, .teal, .ember, .purple, .blue, .pink, .leaf]
        let seed = build.name.utf8.reduce(0) { ($0 + Int($1)) % palette.count }
        let shape = RoundedRectangle(cornerRadius: size * 0.235, style: .continuous)
        ZStack {
            if let image {
                shape.fill(.white)
                Image(decorative: image, scale: 2).resizable().scaledToFit().clipShape(shape)
            } else {
                shape.fill(palette[seed].gradient)
                Text(build.name.prefix(1)).foregroundStyle(.white).font(.system(size: size * 0.52, weight: .bold, design: .rounded))
            }
        }.frame(width: size, height: size)
            .overlay(shape.strokeBorder(.black.opacity(0.07), lineWidth: 0.8))
            .accessibilityHidden(true)
    }
}

struct SmallButton: View {
    let symbol: String
    let title: String
    let action: () -> Void
    @State private var hover = false

    init(_ symbol: String, _ title: String, action: @escaping () -> Void) {
        self.symbol = symbol
        self.title = title
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .medium))
                .frame(width: 30, height: 30).contentShape(Rectangle())
                .background(.primary.opacity(hover ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain).help(title).accessibilityLabel(title).onHover { hover = $0 }
    }
}

struct ActionButton: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    @State private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 14)
            .frame(height: 35)
            .foregroundStyle(primary ? Color.white : Color.primary)
            .background(primary ? Color.ember : Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).fill(.primary.opacity(configuration.isPressed ? 0.13 : hover ? 0.055 : 0)))
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : 0.45)
            .onHover { hover = $0 }
    }
}

struct BuildDrag: ViewModifier {
    let build: Build

    @ViewBuilder func body(content: Content) -> some View {
        if build.isReady {
            content
                .onDrag {
                    let provider = NSItemProvider(object: build.folder as NSURL)
                    provider.suggestedName = build.folder.lastPathComponent
                    return provider
                } preview: {
                    Label(build.folder.lastPathComponent, systemImage: "folder.fill").font(.headline)
                        .padding(12).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
        } else {
            content
        }
    }
}
