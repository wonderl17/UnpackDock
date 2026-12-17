import SwiftUI

extension Color {
    static let ember = Color(red: 0.91, green: 0.32, blue: 0.14)
    static let leaf = Color(red: 0.12, green: 0.61, blue: 0.4)
}

/// Two browser windows tucked into a folder. Shared by the pull-out handle and the app icon.
struct FolderMark: View {
    var body: some View {
        GeometryReader { proxy in
            let unit = min(proxy.size.width, proxy.size.height) / 100
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(red: 0.88, green: 0.3, blue: 0.09))
                    .frame(width: 82, height: 62).offset(y: 7)
                paper(.init(red: 0.99, green: 0.78, blue: 0.43)).rotationEffect(.degrees(-10)).offset(x: -4, y: -11)
                paper(.white).rotationEffect(.degrees(7)).offset(x: 5, y: -8)
                Path { shape in
                    shape.move(to: .init(x: 6, y: 42))
                    shape.addQuadCurve(to: .init(x: 14, y: 33), control: .init(x: 5, y: 33))
                    shape.addLine(to: .init(x: 34, y: 33))
                    shape.addCurve(to: .init(x: 50, y: 41), control1: .init(x: 42, y: 33), control2: .init(x: 42, y: 41))
                    shape.addLine(to: .init(x: 86, y: 41))
                    shape.addQuadCurve(to: .init(x: 94, y: 50), control: .init(x: 95, y: 41))
                    shape.addLine(to: .init(x: 90, y: 80))
                    shape.addQuadCurve(to: .init(x: 79, y: 90), control: .init(x: 89, y: 90))
                    shape.addLine(to: .init(x: 21, y: 90))
                    shape.addQuadCurve(to: .init(x: 10, y: 80), control: .init(x: 11, y: 90))
                    shape.closeSubpath()
                }
                .fill(LinearGradient(colors: [Color(red: 1, green: 0.63, blue: 0.21), .ember],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: .brown.opacity(0.24), radius: 2, y: 2)
                HStack(spacing: -5) {
                    ForEach(0..<2, id: \.self) { _ in
                        Capsule().strokeBorder(.white, lineWidth: 4.5).frame(width: 23, height: 15)
                    }
                }.rotationEffect(.degrees(-35)).offset(y: 15)
            }
            .frame(width: 100, height: 100)
            .scaleEffect(unit)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }.aspectRatio(1, contentMode: .fit).accessibilityHidden(true)
    }

    private func paper(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 6).fill(color)
            .overlay(alignment: .topLeading) {
                HStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { _ in Circle().fill(Color.ember.opacity(0.75)).frame(width: 4) }
                }.padding(6)
            }
            .frame(width: 69, height: 52)
            .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
    }
}
