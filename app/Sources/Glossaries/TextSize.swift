import SwiftUI

/// How big the text of your glossaries is. The line at the top and the messages stay as they are.
enum TextSize: String, CaseIterable {
    case small, normal, large, largest

    var scale: Double {
        switch self {
        case .small: Tuning.textSizes.small
        case .normal: 1
        case .large: Tuning.textSizes.large
        case .largest: Tuning.textSizes.largest
        }
    }
}

extension EnvironmentValues {
    @Entry var textScale = 1.0
}

extension View {
    /// The system font in this size, or as much bigger or smaller as you chose.
    func text(_ size: Double, _ weight: Font.Weight = .regular) -> some View { modifier(Sized(size: size, weight: weight)) }
}

private struct Sized: ViewModifier {
    let size: Double
    let weight: Font.Weight
    @Environment(\.textScale) private var scale

    func body(content: Content) -> some View { content.font(.system(size: size * scale, weight: weight)) }
}
