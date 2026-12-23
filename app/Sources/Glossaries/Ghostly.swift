import GlossariesCore
import SwiftUI

extension EnvironmentValues {
    @Entry var look = Tuning.solid
}

extension View {
    /// For quiet words. All of them have the same grey.
    func grey(isMarked: Bool = false) -> some View { modifier(Grey(isMarked: isMarked)) }
}

private struct Grey: ViewModifier {
    let isMarked: Bool
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.foregroundStyle(.primary.opacity(isMarked && colorScheme == .dark ? Tuning.greyOnDarkMark : Tuning.grey))
    }
}

/// Puts the words on glass, and moves them between hidden, ghost and solid.
/// Turning around halfway is smooth, because every value goes on from where it is.
struct Ghostly: ViewModifier {
    let appearance: PanelState.Appearance
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    static let shape = RoundedRectangle(cornerRadius: 24)
    private var shape: RoundedRectangle { Self.shape }

    func body(content: Content) -> some View {
        let look = look
        let mist = reduceMotion ? 0 : look.mist
        content
            .environment(\.look, look)
            // All of it at once. A part that does not know about ghosts, such as a scroll bar, would stay behind.
            .modifier(Mist(amount: look.mist, motion: Tuning.panel, drift: .zero))
            .animation(animation(solid: Tuning.panel.words), value: appearance)
            .background {
                ZStack {
                    glass.opacity(look.glass)
                    shape.fill(background).opacity(look.shade)
                }
                .mask { shape.padding(mist * Tuning.softEdge).blur(radius: mist * Tuning.softEdge / 2) }
            }
            .modifier(Drift(y: -mist * Tuning.panel.drift))
            .animation(animation(solid: Tuning.panel.shape), value: appearance)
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
        case .solid: colorScheme == .dark ? Tuning.solidDark : Tuning.solid
        }
    }

    private func animation(solid: Double) -> Animation {
        switch appearance {
        case .hidden: .smooth(duration: Tuning.panel.leave)
        case .ghost: .smooth(duration: Tuning.turnGhost)
        case .solid: .smooth(duration: solid)
        }
    }
}

/// How everything moves. 1 is a shapeless cloud, 0 is sharp and in place.
struct Mist: ViewModifier {
    let amount: Double
    var motion = Tuning.part
    /// Which way it is out of place. Up, unless it comes from a side.
    var drift = CGVector(dx: 0, dy: -1)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let far = reduceMotion ? 0 : amount
        content
            .blur(radius: far * motion.blur)
            .opacity(1 - amount)
            .modifier(Drift(x: far * motion.drift * drift.dx, y: far * motion.drift * drift.dy))
    }
}

/// An offset that moves with every frame. A plain one jumps to its end when what it moves is also blurred.
private struct Drift: ViewModifier, Animatable {
    nonisolated var x = 0.0
    nonisolated var y = 0.0
    nonisolated var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(x, y) }
        set { (x, y) = (newValue.first, newValue.second) }
    }

    func body(content: Content) -> some View { content.offset(x: settled(x), y: settled(y)) }

    /// The last bit takes long and is too small to see, but macOS would keep the words a whole pixel off all that time.
    private func settled(_ distance: Double) -> Double { abs(distance) < 0.5 ? 0 : distance }
}

extension View {
    /// For what stays in the view while you do not see it. It can wait a moment before it comes.
    func dissolved(_ isGone: Bool, drift: CGVector = CGVector(dx: 0, dy: -1), wait: Double = 0) -> some View {
        modifier(Mist(amount: isGone ? 1 : 0, drift: drift))
            .animation(isGone ? .leave : .words.delay(wait), value: isGone)
            .allowsHitTesting(!isGone)
            .accessibilityHidden(isGone)
    }
}

/// For what comes and goes.
struct Dissolve: Transition {
    /// Asked anew as it leaves. By then the way out may be another than when it came.
    var drift: @MainActor () -> CGVector = { CGVector(dx: 0, dy: -1) }
    var wait = 0.0

    func body(content: Content, phase: TransitionPhase) -> some View {
        let drift = drift()
        // From one side in, and out on the other.
        let way = phase == .didDisappear ? -drift.dx : drift.dx
        content.dissolved(!phase.isIdentity, drift: CGVector(dx: way, dy: drift.dy), wait: wait)
    }
}

extension AnyTransition {
    static var mist: AnyTransition { mist() }

    static func mist(_ drift: CGVector, wait: Double = 0) -> AnyTransition { mist(wait: wait) { drift } }

    static func mist(wait: Double = 0, drift: @escaping @MainActor () -> CGVector = { CGVector(dx: 0, dy: -1) }) -> AnyTransition {
        let dissolve = AnyTransition(Dissolve(drift: drift, wait: wait))
        return .asymmetric(insertion: dissolve.animation(.words.delay(wait)), removal: dissolve.animation(.leave))
    }
}

extension Animation {
    static let words = smooth(duration: Tuning.part.words)
    static let shape = smooth(duration: Tuning.part.shape)
    static let leave = smooth(duration: Tuning.part.leave)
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

/// Fades the scroll bar of what it is on. That is macOS's own and lies next to what scrolls, so nothing else in there does.
struct ScrollBarFade: ViewModifier, Animatable {
    nonisolated var opacity: Double
    nonisolated var animatableData: Double {
        get { opacity }
        set { opacity = newValue }
    }

    func body(content: Content) -> some View { content.background { Reach(opacity: opacity) } }

    private struct Reach: NSViewRepresentable {
        let opacity: Double

        func makeNSView(context: Context) -> Inside { Inside() }
        func updateNSView(_ view: Inside, context: Context) { view.opacity = opacity }
    }

    private final class Inside: NSView {
        var opacity = 1.0 { didSet { fade() } }
        override func viewDidMoveToWindow() { fade() }
        private func fade() { enclosingScrollView?.verticalScroller?.alphaValue = opacity }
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
