import SwiftUI

struct ReceiptLocationPicker: View {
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
                    Label(home ? "Left at home" : "In Sam’s bag", systemImage: home ? "house" : "bag")
                        .font(.subheadline.bold())
                        .padding(.horizontal, Theme.Spacing.small)
                        .padding(.vertical, Theme.Spacing.tight)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(selected ? Color.paper : Color.ink)
                        .background(selected ? Color.sage : Color.card, in: .rect(cornerRadius: Theme.Radius.control))
                        .overlay(alignment: .bottom) {
                            if selected { Capsule().fill(Color.paper).frame(width: 24, height: 3).padding(.bottom, 5) }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: away)
    }
}
