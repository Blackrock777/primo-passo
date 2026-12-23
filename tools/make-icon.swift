// Recreates the original stair-step icon. The current app uses the bundled TurinIcon artwork.
// Run: swift tools/make-icon.swift <output.png>
import AppKit

let size = 1024.0
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png"
func rgb(_ hex: UInt32) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
// Paper background with a soft vertical warmth.
let grad = CGGradient(colorsSpace: cs, colors: [rgb(0xFBF6EC), rgb(0xF1E8D8)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: size), end: CGPoint(x: 0, y: 0), options: [])
// One connected staircase (CoreGraphics origin is bottom-left); the first step is highlighted.
let k = 1.3                                   // overall scale of the mark inside the tile
let stepW = 200.0 * k, stepH = 150.0 * k, rr = 36.0 * k
let left = (size - 3 * stepW) / 2, base = 205.0
func rounded(_ rect: CGRect, _ r: Double) -> CGPath { CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil) }
let stairs = CGMutablePath()
stairs.addPath(rounded(CGRect(x: left + stepW - 40 * k, y: base, width: stepW * 2 + 40 * k, height: stepH * 2), rr))
stairs.addPath(rounded(CGRect(x: left + stepW * 2, y: base, width: stepW, height: stepH * 3), rr))
ctx.addPath(stairs); ctx.setFillColor(rgb(0x1B2A4A)); ctx.fillPath()
ctx.addPath(rounded(CGRect(x: left, y: base, width: stepW + 4, height: stepH), rr))
ctx.setFillColor(rgb(0xB5532D)); ctx.fillPath()
let cx = left + stepW / 2, top = base + stepH
ctx.setFillColor(rgb(0x2F6B4C))
ctx.fillEllipse(in: CGRect(x: cx - 44 * k, y: top + 150 * k, width: 88 * k, height: 88 * k))
ctx.addPath(rounded(CGRect(x: cx - 60 * k, y: top + 14 * k, width: 120 * k, height: 124 * k), 52 * k)); ctx.fillPath()
let img = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: img)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
