import SwiftUI

/// The same visual vocabulary in rehearsal and at the real desk.
/// These deliberately abstract drawings contain no numbers or scannable codes.
struct PaperPicker: View {
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let selected: CounterPaper?
    var feedback = true
    let pick: (CounterPaper) -> Void

    var body: some View {
        let layout = size.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Theme.Spacing.small))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Spacing.small))
        layout {
            ForEach(CounterPaper.storyPapers) { paper in
                let active = selected == paper
                Button { pick(paper) } label: {
                    let tile = size.isAccessibilitySize
                        ? AnyLayout(HStackLayout(spacing: Theme.Spacing.small))
                        : AnyLayout(VStackLayout(spacing: Theme.Spacing.small))
                    tile {
                        PaperPrint(paper: paper)
                            .frame(maxWidth: 84)
                            .rotationEffect(.degrees(active || reduceMotion ? 0 : -5))
                            .offset(y: active && !reduceMotion ? -4 : 0)
                            .accessibilityHidden(true)
                        Text(paper.title)
                            .lineLimit(2...)
                            .font(.subheadline.bold())
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(size.isAccessibilitySize ? .leading : .center)
                        Image(systemName: active ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(active ? Color.sage : Color.inkSecondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, Theme.Spacing.small)
                    .padding(.vertical, Theme.Spacing.medium)
                    .frame(maxWidth: .infinity)
                    .background(active ? Color.sage.opacity(0.12) : Color.card, in: .rect(cornerRadius: Theme.Radius.control))
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.Radius.control)
                            .strokeBorder(active ? Color.sage : Color.ink.opacity(0.16), lineWidth: active ? 2 : 1)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.24), value: selected)
        .sensoryFeedback(.selection, trigger: feedback ? selected : nil)
    }
}
