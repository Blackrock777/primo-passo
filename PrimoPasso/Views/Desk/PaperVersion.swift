import SwiftUI

/// A monochrome sheet with a folded corner distinguishes a photocopy even
/// when the device is set to grayscale. Both shows the two separate objects.
struct PaperVersion: View {
    let paper: CounterPaper
    let format: DeskCheck.Format

    var body: some View {
        HStack(spacing: -10) {
            if format != .copy {
                PaperPrint(paper: paper)
                    .rotationEffect(.degrees(format == .both ? -9 : 0))
            }
            if format != .original {
                Image(systemName: "doc.fill")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .foregroundStyle(.white, Color.gray)
                    .overlay {
                        PaperPrint(paper: paper)
                            .saturation(0)
                            .scaleEffect(0.70)
                            .offset(y: 3)
                    }
                    .shadow(color: .black.opacity(0.28), radius: 1, y: 1)
                    .rotationEffect(.degrees(format == .both ? 9 : 0))
            }
        }
        .accessibilityHidden(true)
    }
}
