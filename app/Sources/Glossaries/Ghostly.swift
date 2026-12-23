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

    static let shape = RoundedRectangle(cornerRadius: 24)
    private var shape: RoundedRectangle { Self.shape }

    func body(content: Content) -> some View {
        let look = look
        let mist = reduceMotion ? 0 : look.mist
        content
            .environment(\.look, look)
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

/// Frosted glass with a soft edge. Blurs what is behind the window, also before macOS 26.
struct Frost: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        view.maskImage = Self.mask
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}

    private static let mask: NSImage = {
        let soft = Tuning.frostEdge, side = 4 * soft + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            let shadow = NSShadow()
            shadow.shadowColor = .black
            shadow.shadowBlurRadius = soft
            shadow.shadowOffset = NSSize(width: 0, height: 2 * side)
            shadow.set()
            // Only the shadow lands in the image. The shape itself is drawn below it.
            NSBezierPath(roundedRect: rect.insetBy(dx: soft, dy: soft).offsetBy(dx: 0, dy: -2 * side), xRadius: soft, yRadius: soft).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: 2 * soft, left: 2 * soft, bottom: 2 * soft, right: 2 * soft)
        image.resizingMode = .stretch
        return image
    }()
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
