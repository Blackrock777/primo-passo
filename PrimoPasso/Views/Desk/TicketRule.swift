import SwiftUI

/// A perforation like the tear line on a paper tram ticket.
struct TicketRule: View {
    var cutout: Color = .paper

    var body: some View {
        HStack(spacing: Theme.Spacing.small) {
            Circle().fill(cutout).frame(width: 16, height: 16)
            Line().stroke(Color.ink.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .frame(height: 1)
            Circle().fill(cutout).frame(width: 16, height: 16)
        }
        .padding(.horizontal, -8)
        .accessibilityHidden(true)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            }
        }
    }
}
