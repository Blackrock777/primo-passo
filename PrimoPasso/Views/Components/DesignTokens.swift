import SwiftUI

/// Shared spacing and corner radii, so every screen uses the same rhythm.
enum Theme {
    enum Spacing {
        static let tight: CGFloat = 4
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let regular: CGFloat = 16
        static let page: CGFloat = 20
        static let large: CGFloat = 24
    }

    enum Radius {
        static let chip: CGFloat = 10
        static let control: CGFloat = 14
        static let card: CGFloat = 20
    }

    /// Readable line length on iPad and wide iPhone Duo layouts.
    static let readableWidth: CGFloat = 720
}
