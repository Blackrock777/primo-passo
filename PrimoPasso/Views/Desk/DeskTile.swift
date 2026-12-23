import SwiftUI

struct DeskTile<Art: View>: View {
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.verticalSizeClass) private var vertical
    let title: String
    var accent: Color = .sage
    let selected: Bool
    @ContentBuilder let art: Art
    let action: () -> Void

    private var artSize: CGSize {
        if vertical == .compact { return CGSize(width: 46, height: 36) }
        if width == .regular { return CGSize(width: 88, height: 74) }
        return CGSize(width: 62, height: 48)
    }

    var body: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(HStackLayout(spacing: Theme.Spacing.medium))
            : AnyLayout(VStackLayout(spacing: Theme.Spacing.tight))
        Button(action: action) {
            layout {
                art.frame(width: artSize.width, height: artSize.height)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.bold())
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(type.isAccessibilitySize ? .leading : .center)
            }
            .padding(.vertical, vertical == .compact || type.isAccessibilitySize ? Theme.Spacing.small : 6)
            .padding(.trailing, type.isAccessibilitySize ? Theme.Spacing.large : Theme.Spacing.tight)
            .padding(.leading, Theme.Spacing.tight)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(selected ? accent.opacity(0.13) : Color.card, in: .rect(cornerRadius: Theme.Radius.control))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(selected ? accent : Color.ink.opacity(0.14), lineWidth: selected ? 2 : 1)
            }
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .resizable().frame(width: 19, height: 19).foregroundStyle(Color.paper, accent)
                        .padding(Theme.Spacing.tight)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
