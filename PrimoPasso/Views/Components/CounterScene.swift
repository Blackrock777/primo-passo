import SwiftUI

/// Original Canvas illustration of an office counter: staff behind glass, a student in front.
/// Used as a bookend — `.before` opens the story, `.after` closes it with the student holding a card.
struct CounterScene: View {
    enum Stage { case before, after }
    let stage: Stage

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            // Wall and glass partition
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerRadius: 18), with: .color(.card))
            let glass = CGRect(x: w * 0.42, y: h * 0.10, width: w * 0.50, height: h * 0.52)
            ctx.fill(Path(roundedRect: glass, cornerRadius: 10), with: .color(.ink.opacity(0.05)))
            ctx.stroke(Path(roundedRect: glass, cornerRadius: 10), with: .color(.ink.opacity(0.25)), lineWidth: 1.5)
            for i in 1...2 {   // glare lines
                var g = Path()
                let x = glass.minX + glass.width * CGFloat(i) * 0.22
                g.move(to: CGPoint(x: x, y: glass.minY + 10)); g.addLine(to: CGPoint(x: x - 14, y: glass.minY + 38))
                ctx.stroke(g, with: .color(.ink.opacity(0.12)), lineWidth: 2)
            }
            // Staff behind the glass
            let staffHead = CGPoint(x: glass.midX + w * 0.06, y: glass.minY + glass.height * 0.38)
            person(ctx, head: staffHead, r: h * 0.075, color: .inkSecondary)
            // Counter desk
            let desk = CGRect(x: w * 0.30, y: h * 0.60, width: w * 0.66, height: h * 0.14)
            ctx.fill(Path(roundedRect: desk, cornerRadius: 6), with: .color(.ink))
            // Documents on the desk
            ctx.fill(Path(roundedRect: CGRect(x: desk.minX + 18, y: desk.minY - 8, width: 34, height: 10), cornerRadius: 2),
                     with: .color(.paper))
            // Student in front
            let studentHead = CGPoint(x: w * 0.20, y: h * 0.50)
            person(ctx, head: studentHead, r: h * 0.095, color: .terracotta)
            if stage == .after {
                // Holding a card toward the counter
                let card = CGRect(x: studentHead.x + h * 0.14, y: studentHead.y + h * 0.10, width: h * 0.22, height: h * 0.15)
                ctx.fill(Path(roundedRect: card, cornerRadius: 4), with: .color(.sage))
                for j in 0..<3 {
                    var line = Path()
                    let y = card.minY + card.height * (0.3 + CGFloat(j) * 0.2)
                    line.move(to: CGPoint(x: card.minX + 6, y: y)); line.addLine(to: CGPoint(x: card.maxX - 6, y: y))
                    ctx.stroke(line, with: .color(.paper), lineWidth: 1.5)
                }
            } else {
                // A question mark above the student
                let q = ctx.resolve(Text("?").font(.system(size: h * 0.14, weight: .bold, design: .rounded)).foregroundStyle(Color.terracotta))
                ctx.draw(q, at: CGPoint(x: studentHead.x + h * 0.12, y: studentHead.y - h * 0.16))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(stage == .before
            ? "Illustration: a student stands at an office counter. Staff sit behind glass. The student looks unsure."
            : "Illustration: the same counter. The student now holds a situation card toward the staff.")
    }

    private func person(_ ctx: GraphicsContext, head: CGPoint, r: CGFloat, color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: head.x - r, y: head.y - r, width: r * 2, height: r * 2)), with: .color(color))
        var body = Path()
        body.addArc(center: CGPoint(x: head.x, y: head.y + r * 3.1), radius: r * 1.9,
                    startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        ctx.fill(body, with: .color(color.opacity(0.85)))
    }
}

/// A speech bubble rendered as real text, so it scales with Dynamic Type and is read by VoiceOver.
struct SpeechBubble: View {
    let speaker: String
    let text: String
    /// Plain-English meaning, shown immediately under a line in Italian.
    var translation: String? = nil
    var tint: Color = .ink

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
            Text(speaker).font(.caption).bold().foregroundStyle(Color.inkSecondary)
            Text(text).font(.title3).bold().foregroundStyle(tint)
            if let translation {
                Text("In English: \(translation)").font(.body).foregroundStyle(Color.ink)
            }
        }
        .padding(Theme.Spacing.regular)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: .rect(cornerRadius: Theme.Radius.card))
        .overlay { RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(tint.opacity(0.3)) }
        .accessibilityElement(children: .combine)
    }
}
