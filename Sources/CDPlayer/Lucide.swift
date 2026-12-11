import SwiftUI
import AppKit

/// Lucide (https://lucide.dev, ISC) の SVG をテンプレート画像として読む。
/// .app では Contents/Resources/Icons、swift run のときはリポジトリの Assets/Icons から読む。
enum LucideIcon {
    private static var cache: [String: NSImage] = [:]

    private static let sourceDir = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()      // Sources/CDPlayer
        .deletingLastPathComponent()      // Sources
        .deletingLastPathComponent()      // リポジトリ
        .appendingPathComponent("Assets/Icons")

    static func image(_ name: String, size: CGFloat) -> NSImage? {
        let key = "\(name)@\(size)"
        if let cached = cache[key] { return cached }
        let url = Bundle.main.url(forResource: name, withExtension: "svg", subdirectory: "Icons")
            ?? sourceDir.appendingPathComponent("\(name).svg")
        guard let base = NSImage(contentsOf: url), let img = base.copy() as? NSImage else { return nil }
        img.size = NSSize(width: size, height: size)
        img.isTemplate = true
        cache[key] = img
        return img
    }
}

struct Lucide: View {
    let name: String
    var size: CGFloat = 16

    init(_ name: String, size: CGFloat = 16) {
        self.name = name
        self.size = size
    }

    var body: some View {
        if let img = LucideIcon.image(name, size: size) {
            Image(nsImage: img)
                .renderingMode(.template)
                .frame(width: size, height: size)
        } else {
            Image(systemName: "questionmark.circle")
                .frame(width: size, height: size)
        }
    }
}

// MARK: - Liquid Glass(macOS 26 以降)/ それより前はマテリアルで代用

extension View {
    @ViewBuilder
    func glassCircle(prominent: Bool = false) -> some View {
        if #available(macOS 26, *) {
            self.glassEffect(prominent
                             ? .regular.tint(Color.accentColor.opacity(0.45)).interactive()
                             : .regular.interactive(),
                             in: .circle)
        } else {
            self
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.5))
        }
    }

    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 18) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.strokeBorder(.white.opacity(0.18), lineWidth: 0.5))
        }
    }
}

/// 中のガラス同士をなじませるコンテナ(macOS 26 未満ではただの入れ物)。
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}
