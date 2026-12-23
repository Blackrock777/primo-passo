import SwiftUI

struct PrimoPassoWordmark: View {
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { Text("Primo"); lastWord }
            VStack(alignment: .leading, spacing: 0) { Text("Primo"); lastWord }
        }
        .font(.system(.largeTitle, design: .serif, weight: .black).scaled(by: type.isAccessibilitySize ? 1 : 1.45))
        .tracking(-1.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Primo Passo")
        .accessibilityAddTraits(.isHeader)
    }

    private var lastWord: some View {
        Text("Passo").italic()
            .foregroundStyle(Color.azzurro)
            .overlay(alignment: .bottom) {
                BrushMark().fill(Color.pomodoro).frame(height: 9)
            }
    }
}

/// A quick tapering stroke under the second word.
private struct BrushMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: 3), control: CGPoint(x: rect.width * 0.52, y: -4))
        path.addQuadCurve(to: CGPoint(x: 0, y: rect.maxY), control: CGPoint(x: rect.midX, y: 5))
        return path
    }
}
