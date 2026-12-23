import SwiftUI

struct ReceiptLocationPicker: View {
    @Namespace private var journey
    let away: Bool
    let choose: (DemoSession.PermitAnswer) -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let layout = type >= .xxLarge
            ? AnyLayout(VStackLayout(spacing: Theme.Spacing.small))
            : AnyLayout(HStackLayout(spacing: Theme.Spacing.small))
        layout {
            ForEach([false, true], id: \.self) { home in
                let selected = home == away
                Button {
                    choose(home ? .receiptAway : .appliedWithReceipt)
                } label: {
                    HStack(spacing: Theme.Spacing.tight) {
                        ZStack {
                            Image(systemName: home ? "house.fill" : "backpack.fill")
                                .font(.title2)
                            if selected {
                                PaperPrint(paper: .receipt)
                                    .frame(width: 26, height: 23)
                                    .rotationEffect(.degrees(home ? 12 : -12))
                                    .offset(x: 8, y: 4)
                                    .matchedGeometryEffect(id: "receipt", in: journey)
                            }
                        }
                        .frame(width: 36, height: 32)
                        .accessibilityHidden(true)
                        Text(home ? "Left at home" : "In Sam’s bag")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.subheadline.bold())
                    .padding(.horizontal, Theme.Spacing.small)
                    .padding(.vertical, Theme.Spacing.tight)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(selected ? Color.paper : Color.ink)
                    .background(selected ? Color.azzurro : Color.card, in: .rect(cornerRadius: Theme.Radius.control))
                    .overlay(alignment: .bottom) {
                        if selected { Capsule().fill(Color.paper).frame(width: 24, height: 3).padding(.bottom, 5) }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(home ? "Left at home" : "In Sam’s bag")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: away)
    }
}
