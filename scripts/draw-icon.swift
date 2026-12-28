// Draws the Quietdot app icon at every size macOS asks for.
// Usage: swift scripts/draw-icon.swift App/Host/Assets.xcassets/AppIcon.appiconset
import AppKit
import SwiftUI

let out = CommandLine.arguments[1]
func draw(_ px: Int) {
    let c = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let s = CGFloat(px) / 1024
    c.translateBy(x: 0, y: CGFloat(px)); c.scaleBy(x: s, y: -s)
    c.addPath(RoundedRectangle(cornerRadius: 185, style: .continuous).path(in: CGRect(x: 100, y: 100, width: 824, height: 824)).cgPath)
    c.setFillColor(CGColor(srgbRed: 0.043, green: 0.043, blue: 0.043, alpha: 1)); c.fillPath()
    // Artwork is on a 100 by 100 grid inside the tile.
    c.translateBy(x: 100, y: 100); c.scaleBy(x: 8.24, y: 8.24)
    let white = CGColor(srgbRed: 0.953, green: 0.953, blue: 0.953, alpha: 1)
    c.setStrokeColor(white); c.setLineWidth(px <= 32 ? 9 : 7); c.setLineCap(.round)
    c.move(to: CGPoint(x: 22, y: 58)); c.addCurve(to: CGPoint(x: 78, y: 58), control1: CGPoint(x: 20, y: 14), control2: CGPoint(x: 80, y: 14)); c.strokePath()
    c.setFillColor(white)
    for x in [CGFloat(15), 70] { c.addPath(CGPath(roundedRect: CGRect(x: x, y: 51, width: 15, height: 29), cornerWidth: 6, cornerHeight: 6, transform: nil)) }
    c.fillPath()
    let r: CGFloat = px <= 32 ? 11 : 9
    c.setFillColor(CGColor(srgbRed: 0.88, green: 0.133, blue: 0.165, alpha: 1)); c.fillEllipse(in: CGRect(x: 50 - r, y: 64 - r, width: r * 2, height: r * 2))
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/icon-\(px).png"))
}
[16, 32, 64, 128, 256, 512, 1024].forEach(draw)
let images = [16, 32, 128, 256, 512].flatMap { n in [1, 2].map { "{\"idiom\":\"mac\",\"size\":\"\(n)x\(n)\",\"scale\":\"\($0)x\",\"filename\":\"icon-\(n * $0).png\"}" } }
try! "{\"images\":[\(images.joined(separator: ","))],\"info\":{\"author\":\"xcode\",\"version\":1}}".write(toFile: "\(out)/Contents.json", atomically: true, encoding: .utf8)
