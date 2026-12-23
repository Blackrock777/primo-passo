import SwiftUI

struct DeskSide: View {
    @Environment(\.verticalSizeClass) private var vertical
    @Binding var check: DeskCheck
    let side: DeskCheck.Side

    var body: some View {
        let selection = check.selection(for: side)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: Theme.Spacing.small) {
                    if let paper = check.commonPaper {
                        Button {
                            check.select(nil, for: side)
                        } label: {
                            Label("\(side.title) · \(paper.title)", systemImage: "chevron.backward")
                                .font(.subheadline.bold()).frame(minHeight: 44)
                        }
                        .accessibilityLabel("Change \(side.title) document, \(paper.title)")
                        .accessibilityHint("Clears both version choices.")
                        .id("version")
                        Text("Original or copy?")
                            .font(.system(.title2, design: .serif, weight: .bold))
                            .accessibilityAddTraits(.isHeader)
                        FormatPicker(side: side, paper: paper, selected: check.format(for: side)) {
                            check.selectFormat($0, for: side)
                        }
                    } else {
                        Label(side == .staff ? "Office · What do you need?" : "Student · What did you hear?",
                              systemImage: side == .staff ? "building.columns" : "graduationcap")
                            .font(.headline)
                            .foregroundStyle(side == .staff ? Color.sage : Color.azzurro)
                            .accessibilityAddTraits(.isHeader)
                            .id("paper")
                        DeskPaperGrid(side: side, selection: selection, wide: vertical == .compact) {
                            check.select($0, for: side)
                        }
                    }
                    if let result = check.result {
                        Label(result.question, systemImage: result.packingNote == nil ? "questionmark.bubble" : "checkmark.circle.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(result.packingNote == nil ? Color.terracotta : Color.sage)
                            .accessibilityLabel("\(result.title). \(result.question)")
                            .id("answer")
                    } else if vertical != .compact {
                        Text(hint).font(.footnote.weight(.medium)).foregroundStyle(Color.inkSecondary)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, Theme.Spacing.regular)
                .padding(.vertical, Theme.Spacing.tight)
                .frame(maxWidth: vertical == .compact ? 740 : 560)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(.center, for: .alignment)
            .onChange(of: check.commonPaper) {
                proxy.scrollTo(check.commonPaper == nil ? "paper" : "version", anchor: .top)
            }
            .onChange(of: check.result) {
                if check.result != nil { proxy.scrollTo("answer", anchor: .bottom) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Facing \(side.title)")
    }

    private var hint: String {
        if check.commonPaper != nil {
            if check.format(for: side) == nil { return "Tap the version you mean." }
        } else if check.selection(for: side) == nil {
            return side == .staff ? "Tap one document." : "Lay the phone flat. Tap on your own side."
        }
        return "Waiting for the other person…"
    }
}
