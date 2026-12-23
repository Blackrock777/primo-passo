import SwiftUI

struct PaperPrint: View {
    let paper: CounterPaper

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 80, y: size.height / 72)
            let pen = PrintPen(context: context)
            let ink = 0x16394B, cream = 0xFFF4D8, clay = 0xB54228
            switch paper {
            case .kit:
                pen.box(4, 20, 72, 47, ink, radius: 5)
                pen.box(6, 22, 68, 43, 0xCE7F25, radius: 3)
                pen.box(15, 6, 50, 48, ink, radius: 3)
                pen.box(17, 8, 46, 44, cream, radius: 2)
                pen.box(22, 14, 18, 5, clay)
                for y in [24,30,36] { pen.box(22, CGFloat(y), 34, 2, ink) }
                pen.shape([(6,26),(40,47),(74,26),(74,64),(6,64)], 0xF5AE31)
                pen.shape([(6,64),(40,42),(74,64)], 0xFFDC76)
                pen.line([(6,26),(40,47),(74,26)], ink, 2)
            case .receipt:
                pen.box(18, 4, 44, 64, ink, radius: 2)
                pen.box(20, 6, 40, 60, cream)
                pen.box(25, 12, 12, 9, 0x428783)
                pen.box(41, 12, 14, 3, ink)
                pen.box(41, 18, 10, 2, ink)
                for y in [28,33,38,43,48,59] { pen.box(25, CGFloat(y), 28, 1.6, ink) }
                pen.disk(52, 48, 11, clay)
                pen.disk(52, 48, 8, cream)
                pen.line([(48,49),(51,52),(57,44)], clay, 2.5)
            case .passport:
                pen.box(14, 3, 52, 66, ink, radius: 5)
                pen.box(16, 5, 48, 62, 0x893837, radius: 4)
                pen.box(20, 6, 1, 60, 0x60262C)
                pen.box(28, 12, 27, 3, 0xFFDC76, radius: 1)
                pen.disk(42, 34, 13, 0xFFDC76)
                pen.disk(42, 34, 11, 0x893837)
                pen.box(30, 33, 24, 2, 0xFFDC76)
                pen.line([(42,22),(37,28),(37,40),(42,46),(47,40),(47,28),(42,22)], 0xFFDC76, 1.5)
                pen.box(34, 54, 16, 8, 0xFFDC76, radius: 2)
                pen.disk(42, 58, 3, 0x893837)
            case .appointment:
                pen.box(12, 4, 56, 64, ink, radius: 3)
                pen.box(14, 6, 52, 60, cream, radius: 2)
                pen.box(21, 14, 38, 32, ink, radius: 3)
                pen.box(23, 16, 34, 28, 0xFFFDF3)
                pen.box(22, 16, 36, 7, clay)
                for x in [28, 50] { pen.box(CGFloat(x), 11, 3, 8, ink, radius: 1) }
                for x in [26,35,44] {
                    for y in [27,36] { pen.box(CGFloat(x), CGFloat(y), 5, 4, ink) }
                }
                pen.box(21, 51, 26, 2, ink)
                pen.box(21, 56, 23, 2, ink)
                pen.disk(55, 46, 13, 0x357D7A)
                pen.disk(55, 46, 10, cream)
                pen.line([(55,39),(55,46),(61,48)], ink, 2)
            case .permit:
                pen.box(2, 13, 76, 48, ink, radius: 7)
                pen.box(4, 15, 72, 44, 0xA1DACC, radius: 5)
                pen.box(4, 21, 72, 6, 0x357D7A)
                pen.disk(20, 37, 6, ink)
                pen.box(10, 44, 20, 9, ink, radius: 4)
                for y in [33,39,45] { pen.box(37, CGFloat(y), 26, 2, ink) }
                pen.disk(66, 50, 6, 0xFFCE68)
            }
        }
        .aspectRatio(80 / 72, contentMode: .fit)
    }
}
