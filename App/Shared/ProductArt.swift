import HeadphoneShared
import SwiftUI

/// Plain drawings for products without a photo: the kind of thing it is, never a likeness of the exact model.
struct ProductArt: View {
    enum Look { case solid, xray, tint }
    let shape: Product.Shape, look: Look

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 400, y: size.height / 400)
            let pen = Pen(look: look)
            switch shape {
            case .earbuds: pen.mirrored(context) { pen.bud($0) }
            case .neckband: pen.neckband(context)
            case .overEar, .headphone1: pen.overEar(context)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    /// Everything is drawn in a square of 400 by 400.
    private struct Pen {
        let look: Look

        private var body: Color {
            switch look { case .solid: Color(white: 0.17); case .xray: Color(white: 0.86); case .tint: .white.opacity(0.85) }
        }
        private var inner: Color { look == .solid ? Color(white: 0.27) : Color(white: 0.76) }
        private var rim: Color {
            switch look { case .solid: Color(white: 0.44); case .xray: Color(white: 0.5); case .tint: .white }
        }

        func part(_ context: GraphicsContext, _ path: Path) {
            context.fill(path, with: .color(body))
            context.stroke(path, with: .color(rim), lineWidth: 5)
        }

        /// A raised area. Tinted widgets only keep transparency, so there it is cut out instead.
        func detail(_ context: GraphicsContext, _ path: Path) {
            var context = context
            if look == .tint { context.blendMode = .destinationOut }
            context.fill(path, with: .color(look == .tint ? .black.opacity(0.45) : inner))
        }

        func line(_ context: GraphicsContext, _ path: Path, width: CGFloat) {
            let round = { (w: CGFloat) in StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
            context.stroke(path, with: .color(rim), style: round(width))
            if look != .tint { context.stroke(path, with: .color(body), style: round(width - 10)) }
        }

        func mirrored(_ context: GraphicsContext, _ draw: (GraphicsContext) -> Void) {
            draw(context)
            var other = context
            other.translateBy(x: 400, y: 0)
            other.scaleBy(x: -1, y: 1)
            draw(other)
        }

        func bud(_ context: GraphicsContext) {
            part(context, Path(ellipseIn: CGRect(x: 132, y: 100, width: 48, height: 72)))
            part(context, Path(roundedRect: CGRect(x: 46, y: 120, width: 58, height: 212), cornerRadius: 29))
            part(context, Path(ellipseIn: CGRect(x: 42, y: 70, width: 118, height: 124)))
            detail(context, Path(ellipseIn: CGRect(x: 70, y: 98, width: 62, height: 68)))
            detail(context, Path(roundedRect: CGRect(x: 63, y: 214, width: 24, height: 94), cornerRadius: 12))
        }

        func overEar(_ context: GraphicsContext) {
            var band = Path()
            band.move(to: CGPoint(x: 66, y: 236))
            band.addCurve(to: CGPoint(x: 334, y: 236), control1: CGPoint(x: 44, y: -22), control2: CGPoint(x: 356, y: -22))
            line(context, band, width: 34)
            mirrored(context) { side in
                var side = side
                side.translateBy(x: 92, y: 278)
                side.rotate(by: .degrees(10))
                part(side, Path(roundedRect: CGRect(x: -58, y: -84, width: 116, height: 168), cornerRadius: 56))
                detail(side, Path(roundedRect: CGRect(x: -36, y: -60, width: 72, height: 120), cornerRadius: 35))
            }
        }

        func neckband(_ context: GraphicsContext) {
            mirrored(context) { side in
                var cable = Path()
                cable.move(to: CGPoint(x: 74, y: 150))
                cable.addCurve(to: CGPoint(x: 152, y: 84), control1: CGPoint(x: 70, y: 40), control2: CGPoint(x: 132, y: 20))
                side.stroke(cable, with: .color(rim), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                part(side, Path(roundedRect: CGRect(x: 130, y: 72, width: 46, height: 62), cornerRadius: 22))
            }
            var collar = Path()
            collar.move(to: CGPoint(x: 74, y: 160))
            collar.addCurve(to: CGPoint(x: 326, y: 160), control1: CGPoint(x: 50, y: 440), control2: CGPoint(x: 350, y: 440))
            line(context, collar, width: 30)
            mirrored(context) { side in
                part(side, Path(roundedRect: CGRect(x: 50, y: 142, width: 48, height: 116), cornerRadius: 24))
                detail(side, Path(roundedRect: CGRect(x: 64, y: 164, width: 20, height: 60), cornerRadius: 10))
            }
        }
    }
}
