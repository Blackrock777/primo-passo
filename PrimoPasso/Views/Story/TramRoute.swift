import SwiftUI

struct TramRoute: View {
    let chapter: DemoSession.Chapter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var travel

    var body: some View {
        HStack(spacing: 0) {
            ForEach(DemoSession.Chapter.allCases, id: \.self) { stop in
                let visited = stop.rawValue <= chapter.rawValue
                if stop != .encounter {
                    Rectangle().fill(visited ? Color.azzurro : Color.ink.opacity(0.16))
                        .frame(height: 3)
                }
                ZStack {
                    Circle().fill(visited ? Color.azzurro : Color.paper)
                        .strokeBorder(visited ? Color.azzurro : Color.inkSecondary, lineWidth: 2)
                        .frame(width: 10, height: 10)
                    if stop == chapter {
                        Image(systemName: "tram.fill")
                            .resizable().scaledToFit().padding(6)
                            .foregroundStyle(Color.paper)
                            .frame(width: 30, height: 30)
                            .background(Color.azzurro, in: .circle)
                            .matchedGeometryEffect(id: "tram", in: travel)
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: chapter)
        .accessibilityHidden(true)
    }
}
