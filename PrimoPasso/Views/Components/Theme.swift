import SwiftUI
import UIKit

/// The students wear blue and red. Green is reserved for confirmation and progress.
/// Every colour has a dark-mode pair; status is never shown by colour alone.
extension Color {
    static let paper = Color(light: 0xFFFAF1, dark: 0x101727)
    static let card = Color(light: 0xFFFFFF, dark: 0x1C263C)
    static let ink = Color(light: 0x142141, dark: 0xFFF9EE)
    static let inkSecondary = Color(light: 0x424F68, dark: 0xC2CCE1)
    static let sage = Color(light: 0x00654F, dark: 0x86D9B6)
    static let terracotta = Color(light: 0xB5321F, dark: 0xFF9C80)
    static let azzurro = Color(light: 0x1C45C1, dark: 0xA3BFFF)
    static let pomodoro = Color(light: 0xEC4127, dark: 0xFF8F73)

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

struct NotebookCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        // Content layer: a solid paper card, never glass.
        VStack(alignment: .leading, spacing: Theme.Spacing.medium) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.regular)
            .background(Color.card, in: .rect(cornerRadius: Theme.Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Color.ink.opacity(0.10))
            }
            .shadow(color: Color.ink.opacity(0.06), radius: 10, y: 4)
    }
}

/// Content-layer buttons (inside cards and page text). Floating controls use the system
/// `.glass` / `.glassProminent` styles instead.
struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = .ink
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Theme.Spacing.small)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, Theme.Spacing.regular)
            .foregroundStyle(Color.paper)
            .background(tint.opacity(configuration.isPressed ? 0.8 : 1), in: .rect(cornerRadius: type.isAccessibilitySize ? Theme.Radius.control : 25))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .snappy(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Theme.Spacing.small)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, Theme.Spacing.regular)
            .foregroundStyle(Color.ink)
            .background(Color.card.opacity(configuration.isPressed ? 0.7 : 1), in: .rect(cornerRadius: type.isAccessibilitySize ? Theme.Radius.control : 25))
            .overlay { RoundedRectangle(cornerRadius: type.isAccessibilitySize ? Theme.Radius.control : 25).strokeBorder(Color.ink.opacity(0.25)) }
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .snappy(duration: 0.15), value: configuration.isPressed)
    }
}

struct StatusBadge: View {
    let status: TaskStatus?
    var body: some View {
        Label(status?.label ?? "Not answered", systemImage: status?.symbol ?? "circle.dotted")
            .font(.caption).bold()
            .padding(.horizontal, Theme.Spacing.small).padding(.vertical, Theme.Spacing.tight)
            .foregroundStyle(Color.ink)
            .background(Color.ink.opacity(0.08), in: Capsule())
            .accessibilityLabel("Status: \(status?.label ?? "Not answered")")
    }
}

struct DemoLabel: View {
    var body: some View {
        Text("Sam · Practice")
            .font(.caption).bold()
            .padding(.horizontal, Theme.Spacing.medium).padding(.vertical, Theme.Spacing.tight)
            .foregroundStyle(Color.terracotta)
            // A rounded rectangle, not a capsule: at the largest text sizes the label wraps.
            .background(Color.terracotta.opacity(0.12), in: .rect(cornerRadius: Theme.Radius.chip))
            .accessibilityLabel("Demo mode with a fictional sample student. Nothing here changes your own journey.")
    }
}
