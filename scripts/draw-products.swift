// Draws the pictures for products without a photo:  swift scripts/draw-products.swift
// They show the kind of product, never a likeness of an exact model.
import AppKit
import SwiftUI

enum Kind { case body, cushion, face, tip, cable, mark }
struct Part { let path: Path, kind: Kind }
enum Product: String, CaseIterable { case Earbuds, OverEar, Neckband }
enum Look: String, CaseIterable { case light = "", dark = "Dark", xray = "Xray" }

// Everything is drawn in a square of 400 by 400, left side first, then mirrored.
func round(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, turn: CGFloat = 0, corner: CGFloat? = nil) -> Path {
    let box = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
    let path = corner.map { Path(roundedRect: box, cornerRadius: $0, style: .continuous) } ?? Path(ellipseIn: box)
    return path.applying(CGAffineTransform(translationX: x, y: y).rotated(by: turn * .pi / 180))
}
func curve(_ from: CGPoint, _ to: CGPoint, _ one: CGPoint, _ two: CGPoint, width: CGFloat) -> Path {
    var path = Path()
    path.move(to: from)
    path.addCurve(to: to, control1: one, control2: two)
    return path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
}
func both(_ parts: [Part]) -> [Part] {
    parts.flatMap { [$0, Part(path: $0.path.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 400, ty: 0)), kind: $0.kind)] }
}

func parts(_ product: Product) -> [Part] {
    switch product {
    case .Earbuds:
        var stem = Path()
        stem.move(to: CGPoint(x: 60, y: 120))
        stem.addLine(to: CGPoint(x: 68, y: 330))
        stem.addQuadCurve(to: CGPoint(x: 108, y: 330), control: CGPoint(x: 88, y: 362))
        stem.addLine(to: CGPoint(x: 122, y: 150))
        stem.closeSubpath()
        let lean = CGAffineTransform(translationX: 100, y: 200).rotated(by: 5 * .pi / 180).translatedBy(x: -100, y: -200)
        return both([
            Part(path: round(166, 138, 42, 74, turn: 14), kind: .tip),
            Part(path: round(148, 136, 34, 54, turn: 14), kind: .cushion),
            Part(path: stem, kind: .body),
            Part(path: round(104, 118, 112, 116, turn: -18), kind: .body),
            Part(path: round(88, 262, 20, 110, turn: -1, corner: 10), kind: .face),
            Part(path: round(97, 116, 58, 62, turn: -18), kind: .face),
            Part(path: round(88, 328, 8, 8), kind: .mark)
        ].map { Part(path: $0.path.applying(lean), kind: $0.kind) })
    case .OverEar:
        let arm = curve(CGPoint(x: 58, y: 186), CGPoint(x: 70, y: 236), CGPoint(x: 62, y: 202), CGPoint(x: 66, y: 220), width: 14)
        let band = curve(CGPoint(x: 58, y: 190), CGPoint(x: 342, y: 190), CGPoint(x: 62, y: -28), CGPoint(x: 338, y: -28), width: 25)
        let pad = curve(CGPoint(x: 112, y: 62), CGPoint(x: 288, y: 62), CGPoint(x: 160, y: 18), CGPoint(x: 240, y: 18), width: 13)
        return both([Part(path: arm, kind: .cable)]) + [Part(path: band, kind: .body), Part(path: pad, kind: .cushion)] + both([
            Part(path: round(122, 292, 136, 180, turn: 24), kind: .cushion),
            Part(path: round(106, 290, 138, 178, turn: 24), kind: .body),
            Part(path: round(104, 290, 92, 126, turn: 24), kind: .face),
            Part(path: round(124, 330, 9, 9), kind: .mark)
        ])
    case .Neckband:
        let wire = curve(CGPoint(x: 76, y: 140), CGPoint(x: 144, y: 84), CGPoint(x: 78, y: 26), CGPoint(x: 124, y: 24), width: 7)
        let collar = curve(CGPoint(x: 72, y: 190), CGPoint(x: 328, y: 190), CGPoint(x: 40, y: 430), CGPoint(x: 360, y: 430), width: 20)
        return both([Part(path: wire, kind: .cable)]) + [Part(path: collar, kind: .body)] + both([
            Part(path: round(166, 112, 30, 46, turn: -12), kind: .tip),
            Part(path: round(146, 104, 42, 58, turn: -12), kind: .body),
            Part(path: round(142, 104, 18, 30, turn: -12), kind: .face),
            Part(path: round(74, 186, 42, 120, turn: 4, corner: 21), kind: .body),
            Part(path: round(74, 184, 16, 68, turn: 4, corner: 8), kind: .face),
            Part(path: round(70, 232, 7, 7), kind: .mark)
        ])
    }
}

/// Brightness at the top left and the bottom right. Faces run the other way, so they look sunk in.
func shade(_ kind: Kind, _ look: Look) -> (Double, Double) {
    switch (kind, look) {
    case (.body, .light): (0.38, 0.09)
    case (.body, .dark): (0.68, 0.30)
    case (.body, .xray): (0.98, 0.72)
    case (.cushion, .light): (0.20, 0.04)
    case (.cushion, .dark): (0.42, 0.22)
    case (.cushion, .xray): (0.80, 0.58)
    case (.face, .light): (0.07, 0.27)
    case (.face, .dark): (0.27, 0.52)
    case (.face, .xray): (0.74, 0.93)
    case (.tip, .light): (0.30, 0.13)
    case (.tip, .dark): (0.55, 0.32)
    case (.tip, .xray): (0.88, 0.66)
    case (.cable, .light): (0.28, 0.12)
    case (.cable, .dark): (0.42, 0.28)
    case (.cable, .xray): (0.78, 0.62)
    case (.mark, _): (0, 0)
    }
}

struct Art: View {
    let product: Product, look: Look

    var body: some View {
        Canvas { context, _ in
            let open = look == .xray
            for part in parts(product) {
                if part.kind == .mark {
                    context.fill(part.path, with: .color(Color(red: 0.9, green: 0.16, blue: 0.18)))
                    continue
                }
                let box = part.path.boundingRect, (from, to) = shade(part.kind, look)
                context.fill(part.path, with: .linearGradient(
                    Gradient(colors: [from, (from + to) / 2, to].map { Color(white: $0) }),
                    startPoint: CGPoint(x: box.minX, y: box.minY), endPoint: CGPoint(x: box.maxX, y: box.maxY)))
                if part.kind != .cable {
                    // Light along the top left edge, shadow along the bottom right.
                    var edge = context
                    edge.clip(to: part.path)
                    edge.addFilter(.blur(radius: 4))
                    edge.stroke(part.path.applying(.init(translationX: 3, y: 4)), with: .color(.white.opacity(open ? 0.8 : 0.34)), lineWidth: 6)
                    edge.stroke(part.path.applying(.init(translationX: -3, y: -4)), with: .color(.black.opacity(open ? 0.22 : 0.5)), lineWidth: 7)
                }
                context.stroke(part.path, with: .color(open ? Color(white: 0.5).opacity(0.5) : .black.opacity(0.45)), lineWidth: 1.5)
            }
        }
        .frame(width: 400, height: 400)
    }
}

/// Tinted widgets keep only transparency, so turn how bright each point is into how solid it is.
func tint(_ image: CGImage) -> CGImage {
    let side = image.width
    let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
    let data = context.data!.bindMemory(to: UInt8.self, capacity: side * side * 4)
    for i in stride(from: 0, to: side * side * 4, by: 4) where data[i + 3] > 0 {
        let alpha = Double(data[i + 3]) / 255, bright = Double(data[i]) / 255 / alpha
        let solid = UInt8(alpha * (0.22 + 0.78 * min(max((bright - 0.5) / 0.48, 0), 1)) * 255)
        for j in 0..<4 { data[i + j] = solid }
    }
    return context.makeImage()!
}

func write(_ image: CGImage, _ url: URL) throws {
    try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(to: url)
}

MainActor.assumeIsolated {
    let assets = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "../App/Shared/Assets.xcassets").standardizedFileURL
    for product in Product.allCases {
        @MainActor func picture(_ look: Look) -> CGImage { ImageRenderer(content: Art(product: product, look: look)).cgImage! }
        func save(_ name: String, _ files: [(String, CGImage)]) throws {
            let folder = assets.appending(path: name + ".imageset")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var images: [[String: Any]] = []
            for (file, image) in files {
                try write(image, folder.appending(path: file + ".png"))
                var entry: [String: Any] = ["filename": file + ".png", "idiom": "universal"]
                if file == "dark" { entry["appearances"] = [["appearance": "luminosity", "value": "dark"]] }
                images.append(entry)
            }
            let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
            try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys]).write(to: folder.appending(path: "Contents.json"))
        }
        try! save(product.rawValue, [("light", picture(.light)), ("dark", picture(.dark))])
        try! save(product.rawValue + "Xray", [("xray", picture(.xray))])
        try! save(product.rawValue + "Tint", [("tint", tint(picture(.xray)))])
    }
}
