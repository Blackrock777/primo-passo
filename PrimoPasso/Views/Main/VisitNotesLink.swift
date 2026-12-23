import SwiftUI

/// A desk check can be the very first thing a student does. Notes must
/// remain reachable even if the personal route has not been set up.
struct VisitNotesLink: View {
    let instructions: [StaffInstruction]

    var body: some View {
        let open = instructions.count { !$0.resolved }
        HStack(spacing: Theme.Spacing.medium) {
            Image(systemName: "list.bullet.clipboard").font(.title2)
                .foregroundStyle(Color.sage)
            VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                Text("Visit notes").font(.headline)
                if open > 0 {
                    Text("\(open) to do").font(.subheadline)
                } else {
                    Text("View past visits").font(.subheadline)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Color.inkSecondary)
        }
        .padding(Theme.Spacing.regular)
        .background(Color.card, in: .rect(cornerRadius: Theme.Radius.control))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Visit notes")
        .accessibilityValue("\(open) to do")
    }
}
