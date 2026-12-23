import SwiftUI
import UIKit

/// "Arrival notebook" palette: warm paper, deep-blue ink, restrained green and terracotta.
/// Every colour has a dark-mode pair; status is never shown by colour alone.
extension Color {
    static let paper = Color(light: 0xF7F1E6, dark: 0x16181E)
    static let card = Color(light: 0xFFFCF6, dark: 0x22252E)
    static let ink = Color(light: 0x162E3E, dark: 0xE4E9F5)
    static let inkSecondary = Color(light: 0x4A5876, dark: 0xA9B3C9)
    static let sage = Color(light: 0x126251, dark: 0x86C9A2)
    static let terracotta = Color(light: 0xA33C22, dark: 0xEE9A78)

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
        Label("Sam · Practice", systemImage: "theatermasks")
            .font(.caption).bold()
            .padding(.horizontal, Theme.Spacing.medium).padding(.vertical, Theme.Spacing.tight)
            .foregroundStyle(Color.terracotta)
            // A rounded rectangle, not a capsule: at the largest text sizes the label wraps.
            .background(Color.terracotta.opacity(0.12), in: .rect(cornerRadius: Theme.Radius.chip))
            .accessibilityLabel("Demo mode with a fictional sample student. Nothing here changes your own journey.")
    }
}
