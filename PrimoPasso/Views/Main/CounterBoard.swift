import SwiftUI

/// The shared screen never renders the student's facts or notes. Saving is
/// available only after returning to the student's side of the exchange.
struct CounterBoard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var exchange = CounterExchange()
    @State private var reviewing = false
    @AccessibilityFocusState private var titleFocused: Bool

    @State private var facing = false
    @State private var saveFailed = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.page) {
                        Text(reviewing ? "Check before you leave" : "Which document do you mean?")
                            .font(.system(.largeTitle, design: .serif, weight: .bold))
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityFocused($titleFocused)
                            .id("title")
                        if !reviewing {
                            Button {
                                facing = true
                            } label: {
                                Label("Face to face across a desk", systemImage: "person.2")
                                    .frame(minHeight: 44)
                            }
                            .font(.headline)
                            .accessibilityHint("Shows two linked boards, one facing each person.")
                            .fullScreenCover(isPresented: $facing) {
                                AcrossTheDesk(exchange: $exchange)
                            }
                            Text("Please point to a picture or tap it.")
                            PaperPicker(selected: exchange.paper) { exchange.select(.paper($0)) }
                            Button {
                                exchange.select(.other)
                            } label: {
                                Label("Something else", systemImage: exchange.selection == .other ? "checkmark.circle.fill" : "pencil")
                            }
                            .buttonStyle(SecondaryButtonStyle())
                            .accessibilityAddTraits(exchange.selection == .other ? .isSelected : [])
                        }
                        if let question = exchange.question {
                            NotebookCard {
                                Text(question)
                                    .font(.title2.bold())
                                    .foregroundStyle(Color.sage)
                                    .id("question")
                                if reviewing {
                                    Text("Add a follow-up if you need one.")
                                        .font(.subheadline)
                                    ForEach(CounterExchange.Request.allCases) { request in
                                        let active = request == exchange.request
                                        Button {
                                            exchange.request = active ? nil : request
                                        } label: {
                                            Label(request.title, systemImage: active ? "checkmark.circle.fill" : "circle")
                                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                        }
                                        .accessibilityAddTraits(active ? .isSelected : [])
                                    }
                                }
                            }
                            if reviewing {
                                let saved = model.personal.savedQuestions.contains { $0.text == question }
                                Button {
                                    saveFailed = !model.saveQuestion(question, resourceID: SavedQuestion.ownQuestion)
                                } label: {
                                    Label(saved ? "Saved in Help" : "Save question in Help",
                                          systemImage: saved ? "bookmark.fill" : "bookmark")
                                }
                                .buttonStyle(PrimaryButtonStyle(tint: .sage))
                                .disabled(saved || !model.canWrite)
                                if saveFailed {
                                    Text("Couldn’t save the question. Try again before closing.")
                                        .font(.footnote).foregroundStyle(Color.terracotta)
                                }
                                if !model.canWrite {
                                    Text(model.lockedMessage).font(.footnote)
                                }
                                Text("Only the question is saved. Your documents and tasks stay as they were.")
                                    .font(.footnote).foregroundStyle(Color.inkSecondary)
                                Button("Ask about another paper") {
                                    exchange.select(nil)
                                    reviewing = false
                                }
                                .buttonStyle(SecondaryButtonStyle())
                            } else {
                                Button("Back to student") { reviewing = true }
                                    .buttonStyle(PrimaryButtonStyle())
                            }
                        }
                    }
                    .foregroundStyle(Color.ink)
                    .padding(Theme.Spacing.page)
                    .frame(maxWidth: Theme.readableWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: exchange.question) { saveFailed = false }
                .onChange(of: facing) {
                    if !facing && exchange.selection != nil { reviewing = true }
                }
                .onChange(of: reviewing) {
                    proxy.scrollTo("title", anchor: .top)
                    titleFocused = true
                }
                .onChange(of: exchange.selection) {
                    if !facing, let question = exchange.question {
                        proxy.scrollTo("question")
                        AccessibilityNotification.Announcement(question).post()
                    }
                }
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle(reviewing ? "For the student" : "At the counter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                        .accessibilityLabel("Close document board")
                }
            }
        }
    }
}

struct CounterBoardButton: View {
    @State private var presented = false

    var body: some View {
        Button {
            presented = true
        } label: {
            Label("Point to a document", systemImage: "hand.point.up.left")
                .frame(minHeight: 44)
        }
        .font(.headline)
        .accessibilityHint("Opens a picture board to use with staff. It hides your personal details.")
        .fullScreenCover(isPresented: $presented) { CounterBoard() }
    }
}
