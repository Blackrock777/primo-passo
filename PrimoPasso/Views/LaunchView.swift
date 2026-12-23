import SwiftUI

struct LaunchView: View {
    @Environment(\.dynamicTypeSize) private var type
    @State private var showBoard = false

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            if size.width >= 590, size.width > size.height, !type.isAccessibilitySize {
                HStack(spacing: 0) {
                    cover
                        .frame(width: size.width * 0.49)
                        .ignoresSafeArea(edges: [.top, .bottom, .leading])
                    ScrollView { ArrivalInvitation(showBoard: $showBoard) }
                        .defaultScrollAnchor(.center, for: .alignment)
                        .scrollBounceBehavior(.basedOnSize)
                }
            } else {
                let height = size.height + proxy.safeAreaInsets.top
                let artHeight = min(size.width * 1.14, height * (type.isAccessibilitySize ? 0.37 : 0.55))
                ScrollView {
                    VStack(spacing: 0) {
                        cover
                            .frame(height: artHeight)
                        ArrivalInvitation(showBoard: $showBoard)
                            .frame(minHeight: max(0, height - artHeight + 28))
                            .background(Color.paper, in: .rect(topLeadingRadius: 30, topTrailingRadius: 30))
                            .padding(.top, -28)
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .ignoresSafeArea(edges: .top)
            }
        }
        .foregroundStyle(Color.ink)
        .fullScreenCover(isPresented: $showBoard) { CounterBoard() }
    }

    private var cover: some View {
        Color.clear
            .overlay {
                Image(.turinArrival)
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sam and Giulia look over a paper together as a yellow tram passes beneath Turin’s Mole Antonelliana.")
    }
}
