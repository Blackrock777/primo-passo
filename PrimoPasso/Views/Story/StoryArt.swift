import SwiftUI

/// Each print has three horizontal panels. Clip in view coordinates so
/// the portraits and chapters use the same local artwork at every display scale.
struct StoryArt: View {
    enum Panel {
        case counter, folder, walk
        case tram, skyline, campus

        var source: (image: ImageResource, row: CGFloat) {
            switch self {
            case .counter: (.turinScenes, 0)
            case .folder: (.turinScenes, 1)
            case .walk: (.turinScenes, 2)
            case .tram: (.turinPlaces, 0)
            case .skyline: (.turinPlaces, 1)
            case .campus: (.turinPlaces, 2)
            }
        }
    }
    let scene: Panel

    var body: some View {
        PrintDetail(image: scene.source.image, area: CGRect(
            x: 0, y: (scene.source.row + 0.012) / 3, width: 1, height: 0.976 / 3
        ))
        .aspectRatio(3, contentMode: .fit)
        .clipShape(.rect(cornerRadius: Theme.Radius.control))
        .accessibilityHidden(true)
    }
}

enum StoryPerson {
    case sam, giulia, clerk

    var accent: Color {
        switch self {
        case .sam: .azzurro
        case .giulia: .terracotta
        case .clerk: .sage
        }
    }

    var portrait: some View {
        Group {
            switch self {
            case .sam:
                PrintDetail(image: .turinArrival, area: CGRect(x: 0.09, y: 0.13, width: 0.41, height: 0.41))
            case .giulia:
                PrintDetail(image: .turinArrival, area: CGRect(x: 0.55, y: 0.19, width: 0.41, height: 0.41))
            case .clerk:
                PrintDetail(image: .turinScenes, area: CGRect(x: 0.728, y: 0.004, width: 0.235, height: 0.232))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(.circle)
        .accessibilityHidden(true)
    }
}

private struct PrintDetail: View {
    let image: ImageResource
    let area: CGRect

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width / area.width
            let h = proxy.size.height / area.height
            Image(image)
                .resizable()
                .interpolation(.high)
                .frame(width: w, height: h)
                .offset(x: -area.minX * w, y: -area.minY * h)
        }
        .clipped()
        .allowsHitTesting(false)
    }
}
