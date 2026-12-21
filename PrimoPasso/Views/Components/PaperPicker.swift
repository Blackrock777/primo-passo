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
            ForEach(CounterPaper.allCases) { paper in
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

private struct PaperPrint: View {
    let paper: CounterPaper

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 80, y: size.height / 72)
            let pen = PrintPen(context: context)
            let ink = 0x16394B, cream = 0xFFF4D8, clay = 0xB54228
            switch paper {
            case .kit:
                pen.box(4, 20, 72, 47, ink, radius: 5)
                pen.box(6, 22, 68, 43, 0xCE7F25, radius: 3)
                pen.box(15, 6, 50, 48, ink, radius: 3)
                pen.box(17, 8, 46, 44, cream, radius: 2)
                pen.box(22, 14, 18, 5, clay)
                for y in [24,30,36] { pen.box(22, CGFloat(y), 34, 2, ink) }
                pen.shape([(6,26),(40,47),(74,26),(74,64),(6,64)], 0xF5AE31)
                pen.shape([(6,64),(40,42),(74,64)], 0xFFDC76)
                pen.line([(6,26),(40,47),(74,26)], ink, 2)
            case .receipt:
                pen.box(18, 4, 44, 64, ink, radius: 2)
                pen.box(20, 6, 40, 60, cream)
                pen.box(25, 12, 12, 9, 0x428783)
                pen.box(41, 12, 14, 3, ink)
                pen.box(41, 18, 10, 2, ink)
                for y in [28,33,38,43,48,59] { pen.box(25, CGFloat(y), 28, 1.6, ink) }
                pen.disk(52, 48, 11, clay)
                pen.disk(52, 48, 8, cream)
                pen.line([(48,49),(51,52),(57,44)], clay, 2.5)
            case .permit:
                pen.box(2, 13, 76, 48, ink, radius: 7)
                pen.box(4, 15, 72, 44, 0xA1DACC, radius: 5)
                pen.box(4, 21, 72, 6, 0x357D7A)
                pen.disk(20, 37, 6, ink)
                pen.box(10, 44, 20, 9, ink, radius: 4)
                for y in [33,39,45] { pen.box(37, CGFloat(y), 26, 2, ink) }
                pen.disk(66, 50, 6, 0xFFCE68)
            }
        }
        .aspectRatio(80 / 72, contentMode: .fit)
    }
}
