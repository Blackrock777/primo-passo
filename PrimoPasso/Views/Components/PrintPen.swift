import SwiftUI

struct PrintPen {
    var context: GraphicsContext

    private func ink(_ rgb: Int) -> GraphicsContext.Shading {
        .color(Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
                     blue: Double(rgb & 255) / 255))
    }

    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ rgb: Int, radius: CGFloat = 0) {
        context.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius), with: ink(rgb))
    }

    func disk(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ rgb: Int) {
        context.fill(Path(ellipseIn: CGRect(x: x-radius, y: y-radius, width: 2*radius, height: 2*radius)), with: ink(rgb))
    }

    private func path(_ points: [(CGFloat, CGFloat)]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        return path
    }

    func shape(_ points: [(CGFloat, CGFloat)], _ rgb: Int) { context.fill(path(points), with: ink(rgb)) }

    func line(_ points: [(CGFloat, CGFloat)], _ rgb: Int, _ width: CGFloat) {
        context.stroke(path(points), with: ink(rgb), lineWidth: width)
    }
}
