import SwiftUI

struct CounterBoard: View {
    private enum Page { case facing, single, reviewTogether, reviewSingle }

    @Environment(\.dismiss) private var dismiss
    @State private var page: Page = .facing
    @State private var check = DeskCheck()
    @State private var single = CounterExchange()

    var body: some View {
        if page == .facing {
            AcrossTheDesk(check: $check, oneSide: { page = .single },
                          review: { page = .reviewTogether }, close: { dismiss() })
        } else {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.page) {
                        if page == .single {
                            Text("Which document do you mean?")
                                .font(.system(.title, design: .serif, weight: .bold))
                                .accessibilityAddTraits(.isHeader)
                            DeskPaperGrid(side: .student, selection: single.selection) {
                                single.select($0)
                            }
                            if let question = single.question {
                                Text(question).font(.title2.bold()).foregroundStyle(Color.sage)
                                Button("Review privately") { page = .reviewSingle }
                                    .buttonStyle(PrimaryButtonStyle(tint: .sage))
                            } else {
                                Text("Point to a picture. Choose Other to ask for a written name.")
                                    .foregroundStyle(Color.inkSecondary)
                            }
                            Button("Use both sides", systemImage: "person.2") { page = .facing }
                                .buttonStyle(SecondaryButtonStyle())
                        } else {
                            DeskReview(check: page == .reviewTogether ? check : nil, single: $single,
                                       back: returnToBoard, restart: restart)
                        }
                    }
                    .foregroundStyle(Color.ink)
                    .padding(Theme.Spacing.page)
                    .frame(maxWidth: 560, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .id(page)
                .background(Color.paper.ignoresSafeArea())
                .navigationTitle(page == .single ? "At the counter" : "For the student")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }.accessibilityLabel("Close board")
                    }
                }
                .onChange(of: single.selection) {
                    if let question = single.question { AccessibilityNotification.Announcement(question).post() }
                }
            }
        }
    }

    private func returnToBoard() {
        single.request = nil
        page = page == .reviewTogether ? .facing : .single
    }

    private func restart() {
        check = DeskCheck()
        single = CounterExchange()
        returnToBoard()
    }
}
