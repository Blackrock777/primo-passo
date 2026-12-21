import SwiftUI

/// A small, resolution-independent travel print. The drawing uses a 400 × 240 artboard.
/// Only the tram moves, once on arrival. No timer or location service is needed.
struct TurinPostcard: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false

    var body: some View {
        ZStack {
            CityPrint(night: scheme == .dark)
            TramPrint()
                .offset(x: arrived || reduceMotion ? 0 : -95)
        }
        .aspectRatio(5 / 3, contentMode: .fit)
        .clipShape(.rect(cornerRadius: Theme.Radius.card))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Turin, Italy. A yellow tram passes beneath the Mole Antonelliana and the Alps.")
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 1.8)) { arrived = true }
        }
    }
}

private struct CityPrint: View {
    let night: Bool

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 400, y: size.height / 240)
            let pen = PrintPen(context: context)
            let sky = night ? 0x213553 : 0x94CFCA
            let cream = 0xFFF0CC
            let ink = 0x162E3E
            let blue = night ? 0x152B44 : 0x245364
            let sun = night ? 0xFFF0C6 : 0xFFD26E
            let stone = night ? 0x8B5351 : 0xD66842
            let light = night ? 0xCE885B : 0xFAB86E
            pen.box(0, 0, 400, 240, sky)
            pen.disk(248, 77, 54, sun)
            if night {
                for (x,y) in [(25,33),(45,19),(112,56),(156,28),(189,51),(317,39),(367,21)] {
                    pen.disk(CGFloat(x), CGFloat(y), 1.3, cream)
                }
            } else {
                for (x,y,l) in [(0,48,93),(28,43,41),(125,69,67),(301,54,112),(324,49,42)] {
                    pen.box(CGFloat(x), CGFloat(y), CGFloat(l), 6, cream, radius: 3)
                }
            }
            // Long ridges with small snowfields.
            pen.shape([(0,110),(54,74),(85,93),(135,52),(165,88),(180,76),(227,120),
                       (311,84),(350,105),(400,77),(400,179),(0,179)], night ? 0x405874 : 0x5495A5)
            pen.shape([(83,95),(135,52),(165,88),(139,74),(147,93),(123,73),(118,82),
                       (113,80)], night ? 0x8EA5B7 : cream)
            pen.shape([(0,142),(62,113),(84,120),(144,98),(189,124),(253,89),(320,122),
                       (368,99),(400,109),(400,191),(0,191)], blue)
            // Mole Antonelliana. Square drum, curved pavilion, lantern and needle.
            pen.box(215, 120, 71, 52, stone)
            pen.box(211, 115, 79, 6, ink)
            for x in stride(from: 219, through: 280, by: 9) { pen.box(CGFloat(x), 122, 4, 17, cream) }
            pen.shape([(214,115),(227,104),(237,91),(243,77),(257,77),(264,92),(274,105),(287,115)], ink)
            pen.shape([(214,115),(227,104),(237,91),(243,77),(250,77),(240,115)], stone)
            pen.box(240, 74, 20, 4, ink)
            pen.box(244, 62, 12, 12, ink)
            pen.box(246, 64, 3, 10, cream)
            pen.shape([(241,62),(247,51),(250,7),(253,51),(259,62)], ink)
            pen.box(245, 42, 10, 3, ink)
            pen.disk(250, 12, 2, ink)
            for x in [9, 47, 105, 163, 205, 286, 340, 382] {
                let h = CGFloat(x % 23)
                pen.box(CGFloat(x) - 13, 146 - h, 65, 53 + h, light)
                pen.box(CGFloat(x) - 13, 142 - h, 65, 5, stone)
            }
            // The arcades frame both edges of the square.
            for (x, y, width, facade) in [(-18,77,93,stone),(75,106,52,light),(307,101,44,stone),(351,66,61,light)] {
                let a = CGFloat(x), b = CGFloat(y), w = CGFloat(width)
                pen.box(a, b, w, 208 - b, facade)
                pen.box(a - 3, b - 5, w + 6, 6, ink)
                pen.box(a, b + 1, w, 4, cream)
                pen.box(a, 149, w, 5, cream)
                for col in stride(from: a + 8, to: a + w - 9, by: 19) {
                    for row in stride(from: b + 14, to: 136, by: 23) {
                        pen.box(col, row, 9, 14, ink)
                        pen.box(col, row, 4, 14, night ? sun : blue)
                        pen.box(col - 2, row + 14, 14, 2, cream)
                    }
                }
            }
            pen.box(0, 155, 400, 55, stone)
            for x in stride(from: 0, through: 399, by: 27) {
                pen.disk(CGFloat(x + 13), 174, 10, ink)
                pen.box(CGFloat(x + 3), 174, 20, 36, ink)
                pen.box(CGFloat(x + 4), 177, 14, 30, blue)
                pen.box(CGFloat(x + 4), 180, 5, 25, light)
            }
            pen.box(0, 208, 400, 32, blue)
            pen.box(0, 215, 400, 2, light)
            pen.box(0, 225, 400, 2, ink)
            pen.line([(0,103),(160,127),(400,89)], ink, 1.5)
            pen.line([(0,145),(160,127),(400,145)], ink, 1)
            for x in [30, 371] {
                let a = CGFloat(x)
                pen.box(a, 111, 4, 101, ink)
                pen.box(a - 2, 192, 8, 20, ink)
                pen.disk(a + 2, 107, 7, cream)
                pen.box(a - 6, 98, 16, 3, ink)
            }
            for (x, y) in [(109,30),(129,21),(143,34)] {
                let a = CGFloat(x), b = CGFloat(y)
                pen.line([(a-6,b-3),(a,b),(a+6,b-4)], ink, 1.8)
            }
            // A student waiting with a suitcase.
            pen.box(324, 196, 16, 22, ink)
            pen.box(340, 193, 5, 22, ink)
            pen.box(337, 211, 11, 5, ink)
            pen.box(320, 213, 11, 5, ink)
            pen.box(323, 164, 23, 38, 0xDE5936, radius: 8)
            pen.box(340, 169, 13, 25, ink, radius: 5)
            pen.box(342, 181, 9, 3, 0x60ADA2)
            pen.disk(331, 157, 9, 0x9E533A)
            pen.disk(334, 152, 9, ink)
            pen.box(333, 154, 10, 11, ink, radius: 4)
            pen.box(321, 164, 22, 5, sun, radius: 2)
            pen.line([(329,174),(321,186),(310,186)], ink, 4)
            pen.box(308, 186, 2, 14, ink)
            pen.box(297, 194, 20, 22, 0x51AA96, radius: 4)
            pen.box(301, 194, 2, 22, cream)
            pen.disk(302, 217, 2.5, ink)
            pen.disk(313, 217, 2.5, ink)
        }
    }
}

private struct TramPrint: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 400, y: size.height / 240)
            let pen = PrintPen(context: context)
            let ink = 0x162E3E, yellow = 0xF9B733, cream = 0xFFF0CC
            pen.line([(132,153),(160,127),(185,153)], ink, 3)
            pen.box(140,126,37,2,ink)
            for x in [90, 110, 211, 231] {
                pen.disk(CGFloat(x), 208, 8, ink)
                pen.disk(CGFloat(x), 208, 3, 0x78918A)
            }
            pen.box(62, 149, 199, 61, ink, radius: 10)
            pen.box(66, 153, 191, 52, yellow, radius: 7)
            pen.box(67, 159, 189, 26, cream)
            pen.box(66, 190, 191, 4, 0xC45731)
            for i in 0..<10 {
                let x = CGFloat(69 + i * 19)
                if i == 3 || i == 4 || i == 8 {
                    pen.box(x - 1, 158, 18, 47, ink)
                    pen.box(x + 1, 162, 14, 38, 0x376073)
                    pen.box(x + 7, 162, 2, 38, ink)
                } else {
                    pen.box(x, 161, 15, 21, ink, radius: 2)
                    pen.shape([(x,161),(x+12,161),(x,179)], 0x487786)
                    if i % 2 == 0 { pen.disk(x + 10, 179, 4, 0xCD9677) }
                }
            }
            pen.disk(253, 197, 4, cream)
            pen.box(251, 204, 14, 4, ink)
        }
    }
}

/// Flat inks shared by the postcard and the three paper miniatures.
struct PrintPen {
    var context: GraphicsContext

    private func ink(_ rgb: Int) -> GraphicsContext.Shading {
        .color(Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
                     blue: Double(rgb & 255) / 255))
    }

    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ rgb: Int, radius: CGFloat = 0) {
        context.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius), with: ink(rgb))
    }

    func disk(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ rgb: Int) {
        context.fill(Path(ellipseIn: CGRect(x: x-radius, y: y-radius, width: 2*radius, height: 2*radius)), with: ink(rgb))
    }

    private func path(_ points: [(CGFloat, CGFloat)]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        return path
    }

    func shape(_ points: [(CGFloat, CGFloat)], _ rgb: Int) { context.fill(path(points), with: ink(rgb)) }

    func line(_ points: [(CGFloat, CGFloat)], _ rgb: Int, _ width: CGFloat) {
        context.stroke(path(points), with: ink(rgb), lineWidth: width)
    }
}
