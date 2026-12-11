import AppKit

/// メニューバーの「▶ 1:23」を1枚のテンプレート画像として描く。
/// MenuBarExtra のラベルはシステムが画像と文字に分けて並べるので、間隔も縦位置も調整できへん。
/// アイコンの中心と数字の中心(ベースライン + capHeight/2)を同じ高さにそろえる。
enum MenuBarLabelImage {
    static let height: CGFloat = 22
    static let iconSize: CGFloat = 14
    static let gap: CGFloat = 6

    private static var lastKey = ""
    private static var lastImage = NSImage()

    /// 表示する文字列が変わったときだけ描き直す(1秒に1回くらい)。
    static func image(icon: NSImage?, iconName: String, time: String) -> NSImage {
        let key = "\(iconName) \(time)"
        if key == lastKey { return lastImage }
        lastImage = render(icon: icon, time: time)
        lastKey = key
        return lastImage
    }

    static func render(icon: NSImage?, time: String) -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
        let text = time as NSString
        let textWidth = ceil(text.size(withAttributes: attrs).width)
        let width = iconSize + gap + textWidth

        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            let midY = height / 2
            // アイコン: 24x24 の Lucide はどれも中心が (12, 12) なので、箱の中心をそろえるだけでええ
            icon?.draw(in: NSRect(x: 0, y: midY - iconSize / 2, width: iconSize, height: iconSize))
            // 数字: 見た目の中心 = ベースライン + capHeight/2 を midY に合わせる
            let baseline = midY - font.capHeight / 2
            // draw(at:) の y は行の下端(ベースライン + descender)
            text.draw(at: NSPoint(x: iconSize + gap, y: baseline + font.descender), withAttributes: attrs)
            return true
        }
        image.isTemplate = true
        return image
    }
}
