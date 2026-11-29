import Cocoa
import ImageIO
import UniformTypeIdentifiers

let S = 1024
let cs = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(data: nil, width: S, height: S, bitsPerComponent: 8,
                          bytesPerRow: 0, space: cs,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
    exit(1)
}

ctx.setAllowsAntialiasing(true)
ctx.interpolationQuality = .high

// 圆角底板
let inset: CGFloat = 36
let rect = CGRect(x: inset, y: inset, width: CGFloat(S) - inset * 2, height: CGFloat(S) - inset * 2)
let path = CGPath(roundedRect: rect, cornerWidth: 190, cornerHeight: 190, transform: nil)
ctx.addPath(path)
ctx.clip()

// 背景渐变
let grad = CGGradient(colorsSpace: cs, colors: [
    CGColor(red: 0.05, green: 0.07, blue: 0.14, alpha: 1),
    CGColor(red: 0.02, green: 0.30, blue: 0.42, alpha: 1)
] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: CGFloat(S)), end: CGPoint(x: CGFloat(S), y: 0), options: [])

// 监视环
ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.12))
ctx.setLineWidth(26)
ctx.strokeEllipse(in: CGRect(x: 150, y: 150, width: 724, height: 724))

// 心跳线
ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.95))
ctx.setLineWidth(44)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
let pts: [CGPoint] = [
    CGPoint(x: 140, y: 500),
    CGPoint(x: 280, y: 500),
    CGPoint(x: 360, y: 660),
    CGPoint(x: 460, y: 330),
    CGPoint(x: 545, y: 610),
    CGPoint(x: 640, y: 500),
    CGPoint(x: 884, y: 500)
]
ctx.beginPath()
ctx.addLines(between: pts)
ctx.strokePath()

// 状态点
ctx.setFillColor(CGColor(red: 0.30, green: 0.92, blue: 0.56, alpha: 1))
ctx.fillEllipse(in: CGRect(x: 800, y: 800, width: 120, height: 120))

guard let img = ctx.makeImage() else { exit(1) }
let url = URL(fileURLWithPath: "icon_1024.png")
guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    exit(1)
}
CGImageDestinationAddImage(dest, img, nil)
CGImageDestinationFinalize(dest)
print("ok")
