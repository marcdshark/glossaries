import GlossariesCore
import SwiftUI

struct PanelView: View {
    let model: AppModel
    let onDrag: (_ isDone: Bool) -> Void

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topTrailing) {
                Button(action: model.close) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .modifier(Fading())
                .accessibilityLabel(Words.close)
                .padding(10)
            }
            .overlay { EdgeGlow(edge: model.edge) }
            .modifier(Ghostly(appearance: appearance))
            .gesture(
                // An unsteady click is still a click.
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .onChanged { _ in onDrag(false) }
                    .onEnded { _ in onDrag(true) })
    }

    /// A message never turns into a ghost.
    private var appearance: PanelState.Appearance {
        model.isMessage && model.appearance == .ghost ? .solid : model.appearance
    }

    @ViewBuilder private var content: some View {
        if !model.isAllowed {
            MessageView(title: Words.permissionTitle, text: Words.permissionReason, ask: model.askPermission)
        } else if model.glossaries.isEmpty {
            MessageView(title: Words.noGlossariesTitle, text: Words.noGlossaries(in: model.folder.path))
        } else if model.isSettingUp {
            MessageView(title: Words.readyTitle, text: Words.ready(model.keyCode, model.mode))
        } else if model.isGreeting {
            MessageView(title: Words.greetingTitle, text: Words.greeting(model.keyCode, model.mode))
        } else {
            PagesView(model: model)
        }
    }
}

struct GlossaryView: View {
    let glossary: Glossary
    @Environment(\.look) private var look

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [column], spacing: Tuning.gap.height) {
                ForEach(Array(glossary.terms.enumerated()), id: \.offset) { _, term in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(term.name)
                            .font(.system(size: 18, weight: .bold))
                            .modifier(StaysInGhost(reach: Tuning.frostReach))
                        Text(term.explanation)
                            .font(.system(size: 12))
                            .foregroundStyle(.primary.opacity(0.7))
                            .opacity(look.quiet)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(EdgeInsets(top: SoftEnds.top, leading: Tuning.edge, bottom: Tuning.edge, trailing: Tuning.edge))
        }
        .modifier(SoftEnds())
    }

    /// As many columns as fit. A block may be squeezed a little, for a scroll bar or a slightly smaller screen.
    private var column: GridItem {
        GridItem(.adaptive(minimum: Tuning.block * 0.9), spacing: Tuning.gap.width, alignment: .topLeading)
    }
}

/// Faded but still readable in a ghost, on a patch of frosted glass: terms, and the names in the full list.
struct StaysInGhost: ViewModifier {
    /// How far the patch goes past the word.
    let reach: CGSize
    @Environment(\.look) private var look

    func body(content: Content) -> some View {
        content
            .opacity(look.terms)
            .background {
                Frost()
                    .padding(.horizontal, -reach.width)
                    .padding(.vertical, -reach.height)
                    .opacity(look.frost)
            }
    }
}

/// What scrolls out of sight fades instead of being cut through. As small as the empty space, so at rest nothing fades.
struct SoftEnds: ViewModifier {
    /// Between the row of names and what is below it.
    static let top = 10.0

    func body(content: Content) -> some View {
        content
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: Self.top)
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: Tuning.edge)
                }
            }
            // Next to the edge you can hold, not under it.
            .contentMargins(.trailing, Tuning.grab, for: .scrollIndicators)
    }
}

/// A soft light along the edge or corner you can take hold of.
private struct EdgeGlow: View {
    let edge: PanelEdge?

    var body: some View {
        ZStack {
            if let edge {
                Ghostly.shape
                    .inset(by: 4)
                    .strokeBorder(.primary.opacity(0.7), lineWidth: 3)
                    .mask(alignment: alignment(edge)) { spot(edge).blur(radius: 10) }
                    .transition(.opacity)
                    .id(edge.rawValue)
            }
        }
        .allowsHitTesting(false)
        // The short wait keeps it quiet when the mouse only passes by.
        .animation(.easeOut(duration: 0.2).delay(edge == nil ? 0 : 0.08), value: edge?.rawValue)
    }

    /// A corner lights up around the curve, a side along its whole length.
    @ViewBuilder private func spot(_ edge: PanelEdge) -> some View {
        switch edge {
        case .left, .right: Rectangle().frame(width: 40).padding(.vertical, 50)
        case .top, .bottom: Rectangle().frame(height: 40).padding(.horizontal, 50)
        default: Circle().frame(width: 90, height: 90).offset(x: edge.contains(.left) ? -20 : 20, y: edge.contains(.top) ? -20 : 20)
        }
    }

    private func alignment(_ edge: PanelEdge) -> Alignment {
        Alignment(
            horizontal: edge.contains(.left) ? .leading : edge.contains(.right) ? .trailing : .center,
            vertical: edge.contains(.top) ? .top : edge.contains(.bottom) ? .bottom : .center)
    }
}

private struct MessageView: View {
    let title: String
    let text: String
    var ask: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            Text(title).font(.system(size: 18, weight: .bold))
            Text(text).foregroundStyle(.primary.opacity(0.7))
            if let ask {
                Button(Words.permissionButton, action: ask).controlSize(.large)
                Text(Words.permissionHint).font(.system(size: 12)).foregroundStyle(.primary.opacity(0.7))
            }
        }
        .multilineTextAlignment(.center)
        .padding(EdgeInsets(top: 20, leading: 40, bottom: 20, trailing: 40))
        .modifier(Fading())
    }
}

/// As faded as the terms.
private struct Fading: ViewModifier {
    @Environment(\.look) private var look

    func body(content: Content) -> some View { content.opacity(look.terms) }
}
