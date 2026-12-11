// アプリアイコンを描いて Assets/AppIcon.png (1024x1024) に書き出す。
// 実行: swift scripts/make-icon.swift
// 外部の画像は使わず、すべてこのコードで描く(自由に公開できるように)。
//
// デザイン: パネルと同じ藍〜すみれのタイルに、Lucide の disc-3 と同じ形の白い線画のCD。
import AppKit

let size: CGFloat = 1024
let outURL = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()      // scripts
    .deletingLastPathComponent()      // リポジトリ
    .appendingPathComponent("Assets/AppIcon.png")

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha)
}

func gradient(_ colors: [CGColor], _ locations: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors as CFArray, locations: locations)!
}

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))

// MARK: タイル(macOS の標準的な余白: 1024 の中に 824 角、角丸 185)
let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)
let tile = CGPath(roundedRect: tileRect, cornerWidth: 185, cornerHeight: 185, transform: nil)

// タイルの影
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0x000000, 0.30))
ctx.addPath(tile)
ctx.setFillColor(rgb(0x2B1677))
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(tile)
ctx.clip()

// 背景: 上のすみれから下の藍へ、なだらかに
ctx.drawLinearGradient(gradient([rgb(0x6C4CF0), rgb(0x4526B8), rgb(0x23116A)], [0, 0.5, 1]),
                       start: CGPoint(x: 512, y: tileRect.maxY), end: CGPoint(x: 512, y: tileRect.minY),
                       options: [])
// 上のほうをほんのり明るく(光が上から当たってる感じ)
ctx.drawRadialGradient(gradient([rgb(0x9C86FF, 0.40), rgb(0x9C86FF, 0)], [0, 1]),
                       startCenter: CGPoint(x: 512, y: tileRect.maxY + 40), startRadius: 0,
                       endCenter: CGPoint(x: 512, y: tileRect.maxY + 40), endRadius: 620, options: [])

// 上辺に沿ったガラスのような光
ctx.drawLinearGradient(gradient([rgb(0xFFFFFF, 0.16), rgb(0xFFFFFF, 0)], [0, 1]),
                       start: CGPoint(x: 512, y: tileRect.maxY), end: CGPoint(x: 512, y: tileRect.maxY - 180),
                       options: [])
ctx.restoreGState()

// 細い明るいふち(上が明るく、下は消える)
ctx.saveGState()
let rimInset: CGFloat = 2
let rim = CGPath(roundedRect: tileRect.insetBy(dx: rimInset, dy: rimInset),
                 cornerWidth: 185 - rimInset, cornerHeight: 185 - rimInset, transform: nil)
ctx.addPath(rim)
ctx.setLineWidth(4)
ctx.replacePathWithStrokedPath()
ctx.clip()
ctx.drawLinearGradient(gradient([rgb(0xFFFFFF, 0.45), rgb(0xFFFFFF, 0.08), rgb(0xFFFFFF, 0.02)], [0, 0.5, 1]),
                       start: CGPoint(x: 512, y: tileRect.maxY), end: CGPoint(x: 512, y: tileRect.minY),
                       options: [])
ctx.restoreGState()

// MARK: CD(Lucide disc-3 の形を 24x24 → タイルの中に拡大)
// disc-3: circle(12,12,r10), path "M6 12c0-1.7.7-3.2 1.8-4.2", circle(12,12,r2), path "M18 12c0 1.7-.7 3.2-1.8 4.2"
let unit: CGFloat = 25            // 24 の座標 1 あたりの px(外周の直径が 500px)
let origin = CGPoint(x: 512 - 12 * unit, y: 512 + 12 * unit) // SVG は y が下向きなので上下を反転
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * unit, y: origin.y - y * unit) }

let disc = CGMutablePath()
disc.addEllipse(in: CGRect(x: p(2, 22).x, y: p(2, 22).y, width: 20 * unit, height: 20 * unit))
disc.addEllipse(in: CGRect(x: p(10, 14).x, y: p(10, 14).y, width: 4 * unit, height: 4 * unit))
disc.move(to: p(6, 12))
disc.addCurve(to: p(7.8, 7.8), control1: p(6, 10.3), control2: p(6.7, 8.8))
disc.move(to: p(18, 12))
disc.addCurve(to: p(16.2, 16.2), control1: p(18, 13.7), control2: p(17.3, 15.2))

// ごく薄い影をつけて白で描く。線の太さは Lucide(2/24)より少し太めにして、16px でも読めるように
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: rgb(0x0E0538, 0.35))
ctx.addPath(disc)
ctx.setLineWidth(2.1 * unit)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.setStrokeColor(rgb(0xFFFFFF))
ctx.strokePath()
ctx.restoreGState()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: outURL)
print("wrote \(outURL.path)")
