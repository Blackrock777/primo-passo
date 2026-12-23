import SwiftUI

struct FormatPicker: View {
    @Environment(\.dynamicTypeSize) private var type
    let side: DeskCheck.Side
    let paper: CounterPaper
    let selected: DeskCheck.Format?
    let choose: (DeskCheck.Format) -> Void

    var body: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Theme.Spacing.small))
            : AnyLayout(HStackLayout(spacing: Theme.Spacing.small))
        layout {
            ForEach(DeskCheck.Format.allCases) { format in
                DeskTile(title: format.title, accent: side == .staff ? .sage : .azzurro, selected: selected == format) {
                    PaperVersion(paper: paper, format: format)
                } action: {
                    choose(format)
                }
                .accessibilityIdentifier("\(side.rawValue).\(format.title)")
                .accessibilityHint(format == .both ? "Original and copy" : format.title)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .sensoryFeedback(.selection, trigger: selected)
    }
}
