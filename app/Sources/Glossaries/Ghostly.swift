import GlossariesCore
import SwiftUI

extension EnvironmentValues {
    @Entry var look = Tuning.solid
}

/// Puts the words on glass, and moves them between hidden, ghost and solid.
/// Turning around halfway is smooth, because every value goes on from where it is.
struct Ghostly: ViewModifier {
    let appearance: PanelState.Appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private let shape = RoundedRectangle(cornerRadius: 24)

    func body(content: Content) -> some View {
        let look = look
        let mist = reduceMotion ? 0 : look.mist
        content
            .environment(\.look, look)
            .opacity(look.terms)
            .blur(radius: mist * Tuning.blur)
            .animation(animation(solid: Tuning.solidWords), value: appearance)
            .background {
                ZStack {
                    glass.opacity(look.glass)
                    shape.fill(background).opacity(look.shade)
                }
                .mask { shape.padding(mist * Tuning.softEdge).blur(radius: mist * Tuning.softEdge / 2) }
            }
            .offset(y: -mist * Tuning.drift)
            .animation(animation(solid: Tuning.solidGlass), value: appearance)
    }

    private var background: Color { Color(nsColor: .windowBackgroundColor) }

    @ViewBuilder private var glass: some View {
        if #available(macOS 26, *) {
            Color.clear.glassEffect(.regular, in: shape)
        } else {
            Blur().clipShape(shape)
        }
    }

    private var look: Look {
        switch appearance {
        case .hidden: Tuning.hidden
        case _ where reduceTransparency: Tuning.opaque
        case .ghost: Tuning.ghost
        case .solid: Tuning.solid
        }
    }

    private func animation(solid: Double) -> Animation {
        switch appearance {
        case .hidden: .smooth(duration: Tuning.dissolve)
        case .ghost: .smooth(duration: Tuning.turnGhost)
        case .solid: .smooth(duration: solid)
        }
    }
}

private struct Blur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
