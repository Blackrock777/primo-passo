import SwiftUI

/// Neither side has access to records. Review leaves this view before
/// the student can see or save personal information.
struct AcrossTheDesk: View {
    @Environment(\.dynamicTypeSize) private var type
    @Binding var check: DeskCheck
    let oneSide: () -> Void
    let review: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            DeskSide(check: $check, side: .staff)
                .rotationEffect(.degrees(180))
                .background(Color.sage.opacity(0.11))
                .accessibilitySortPriority(1)
            HStack(spacing: 0) {
                Color.sage
                Color.card
                Color.terracotta
            }
            .frame(width: 60, height: 4)
            .clipShape(.capsule)
            .frame(maxWidth: .infinity)
            .background(Color.ink.opacity(0.12))
            .accessibilityHidden(true)
            DeskSide(check: $check, side: .student)
                .background(Color.azzurro.opacity(0.075))
                .accessibilitySortPriority(2)
            Divider()
            HStack(spacing: Theme.Spacing.small) {
                Button("Close board", systemImage: "xmark", action: close)
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
                    .buttonStyle(.glass)
                if type.isAccessibilitySize {
                    Button(check.result == nil ? "Solo" : "Review", action: check.result == nil ? oneSide : review)
                        .accessibilityLabel(check.result == nil ? "One-sided board" : "Review privately")
                        .buttonStyle(PrimaryButtonStyle(tint: .sage))
                } else if check.result != nil {
                    Button("Review privately", action: review)
                        .buttonStyle(PrimaryButtonStyle(tint: .azzurro))
                } else {
                    Button("One-sided board", systemImage: "rectangle.portrait", action: oneSide)
                        .buttonStyle(SecondaryButtonStyle())
                }
                Button("Clear both sides", systemImage: "arrow.counterclockwise") {
                    check = DeskCheck()
                }
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
                .buttonStyle(.glass)
            }
            .frame(maxWidth: 550)
            .padding(.horizontal, Theme.Spacing.medium)
            .padding(.vertical, Theme.Spacing.small)
        }
        .background(Color.paper.ignoresSafeArea())
        .foregroundStyle(Color.ink)
        .onChange(of: check.result) {
            if let result = check.result {
                AccessibilityNotification.Announcement("\(result.title). \(result.question)").post()
            }
        }
        .onChange(of: check.commonPaper) {
            if let paper = check.commonPaper {
                AccessibilityNotification.Announcement("\(paper.title). Each choose original, copy or both.").post()
            }
        }
    }
}
