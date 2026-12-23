import SwiftUI

struct GiuliaFollowUps: View {
    let plan: GiuliaPlan
    let followUp: (GiuliaRequest) -> Void
    let ask: (String) -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        if plan.subject == .unrelated {
            GiuliaStarters(ask: ask)
        } else {
            let layout = type >= .xLarge
                ? AnyLayout(VStackLayout(spacing: Theme.Spacing.small))
                : AnyLayout(HStackLayout(spacing: Theme.Spacing.small))
            layout {
                if plan.subject == .lostReceipt {
                    Button("It’s at home") { ask("Actually, it’s at home") }
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color.azzurro.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.control))
                }
                ForEach(options, id: \.self) { request in
                    Button { followUp(request) } label: {
                        Text(request.label)
                            .font(.subheadline.bold())
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, Theme.Spacing.small)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.azzurro.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.control))
                            .contentShape(.rect)
                    }
                    .foregroundStyle(Color.azzurro)
                }
            }
        }
    }

    private var options: [GiuliaRequest] {
        let choices: [GiuliaRequest] = switch plan.subject {
        case .lostReceipt: [.findPeople, .practice]
        case .appointment: [.whenAndWhere, .whatToBring, .findPeople]
        case .taxCode, .permitKit, .healthCover: [.whatToBring, .findPeople, .practice]
        case .housing, .community: [.findPeople, .practice, .explain]
        default: [.findPeople, .originalOrCopy, .practice]
        }
        return Array(choices.filter { $0 != plan.request }.prefix(plan.subject == .lostReceipt ? 1 : 2))
    }
}
