import SwiftUI

/// The same six positions on either side. Each row grows with its longest label.
struct DeskPaperGrid: View {
    @Environment(\.dynamicTypeSize) private var type
    let side: DeskCheck.Side
    let selection: CounterExchange.Selection?
    var wide = false
    let pick: (CounterExchange.Selection) -> Void

    private var columns: Int {
        if type.isAccessibilitySize { return 1 }
        if type >= .xxLarge { return 2 }
        return wide ? 6 : 3
    }

    var body: some View {
        let options = CounterPaper.allCases.map(CounterExchange.Selection.paper) + [.other]
        Grid(horizontalSpacing: Theme.Spacing.small, verticalSpacing: Theme.Spacing.small) {
            ForEach(0..<((options.count + columns - 1) / columns), id: \.self) { row in
                GridRow {
                    ForEach(0..<min(columns, options.count - row * columns), id: \.self) { column in
                        let option = options[row * columns + column]
                        DeskTile(title: option.title, accent: side == .staff ? .sage : .azzurro, selected: selection == option) {
                            switch option {
                            case .paper(let paper):
                                PaperPrint(paper: paper)
                            case .other:
                                Image(systemName: "questionmark.circle.dashed")
                                    .font(.largeTitle).foregroundStyle(Color.inkSecondary)
                            }
                        } action: {
                            pick(option)
                        }
                        .accessibilityIdentifier("\(side.rawValue).\(option.title)")
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

extension CounterExchange.Selection {
    var title: String {
        switch self {
        case .paper(let paper): paper.title
        case .other: "Other"
        }
    }
}
