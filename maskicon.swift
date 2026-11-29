import Foundation
import AppKit

let src = ProcessInfo.processInfo.arguments[1]
let dst = ProcessInfo.processInfo.arguments[2]
let canvas = 1024
let content = 824
let margin = (canvas - content) / 2
let inset = 3

guard let img = NSImage(contentsOfFile: src), let tiff = img.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff) else { fatalError("load fail") }
let w = rep.pixelsWide, h = rep.pixelsHigh
var minX = w, minY = h, maxX = 0, maxY = 0
for y in stride(from: 0, to: h, by: 2) {
    for x in stride(from: 0, to: w, by: 2) {
        guard let c = rep.colorAt(x: x, y: y) else { continue }
        let lum = max(c.redComponent, max(c.greenComponent, c.blueComponent))
        if lum < 0.92 {
            if x < minX { minX = x }; if x > maxX { maxX = x }
            if y < minY { minY = y }; if y > maxY { maxY = y }
        }
    }
}
// 如果本身就是满版画面（浅色底），直接用整幅，不做裁切，避免居中偏移
var bw0 = maxX - minX + 1, bh0 = maxY - minY + 1
if bw0 > Int(Double(w) * 0.85) && bh0 > Int(Double(h) * 0.85) {
    minX = 0; minY = 0; bw0 = w; bh0 = h
} else {
    minX += inset * 2; minY += inset * 2; maxX -= inset * 2; maxY -= inset * 2
    bw0 = maxX - minX + 1; bh0 = maxY - minY + 1
}
var bw = bw0, bh = bh0
if ProcessInfo.processInfo.arguments.count > 3, ProcessInfo.processInfo.arguments[3] == "nocrop" {
    minX = 0; minY = 0; bw = w; bh = h
}

let out = NSImage(size: NSSize(width: canvas, height: canvas))
out.lockFocus()
NSColor.clear.set()
NSRect(x: 0, y: 0, width: canvas, height: canvas).fill()
let rect = NSRect(x: margin, y: margin, width: content, height: content)
let radius = CGFloat(content) * 0.2237
NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).addClip()
let srcRect = NSRect(x: minX, y: rep.pixelsHigh - maxY - 1, width: bw, height: bh)
rep.draw(in: rect, from: srcRect, operation: .copy, fraction: 1.0, respectFlipped: true, hints: nil)
out.unlockFocus()

guard let t2 = out.tiffRepresentation, let r2 = NSBitmapImageRep(data: t2),
      let png = r2.representation(using: .png, properties: [:]) else { fatalError("save") }
try png.write(to: URL(fileURLWithPath: dst))
print("content", bw, bh)
