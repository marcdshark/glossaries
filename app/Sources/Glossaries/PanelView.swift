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
                .accessibilityLabel(Words.close)
                .padding(10)
            }
            .modifier(Ghostly(appearance: appearance))
            .gesture(
                DragGesture(minimumDistance: 3, coordinateSpace: .global)
                    .onChanged { _ in onDrag(false) }
                    .onEnded { _ in onDrag(true) })
    }

    /// The messages during setup never turn into a ghost.
    private var appearance: PanelState.Appearance {
        model.isSettingUp && model.appearance == .ghost ? .solid : model.appearance
    }

    @ViewBuilder private var content: some View {
        if !model.isAllowed {
            MessageView(title: Words.permissionTitle, text: Words.permissionReason, ask: model.askPermission)
        } else if model.isSettingUp {
            MessageView(title: Words.readyTitle, text: Words.ready(model.keyCode, model.mode))
        } else if model.isGreeting {
            MessageView(title: Words.greetingTitle, text: Words.greeting(model.keyCode, model.mode))
        } else if let glossary = model.glossary {
            GlossaryView(glossary: glossary).id(glossary.id)
        } else {
            Text(Words.noGlossaries(in: model.folder.path)).padding(40)
        }
    }
}

private struct GlossaryView: View {
    /// Between the name and the first row.
    private static let top = 12.0
    let glossary: Glossary
    @Environment(\.look) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(glossary.name)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .opacity(look.quiet)
                .padding(EdgeInsets(top: 16, leading: Tuning.edge, bottom: 4, trailing: 48))
            ScrollView {
                LazyVGrid(columns: [column], spacing: Tuning.gap.height) {
                    ForEach(Array(glossary.terms.enumerated()), id: \.offset) { _, term in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(term.name)
                                .font(.system(size: 18, weight: .bold))
                                .background { Halo() }
                            Text(term.explanation)
                                .font(.system(size: 12))
                                .foregroundStyle(.primary.opacity(0.7))
                                .opacity(look.quiet)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(EdgeInsets(top: Self.top, leading: Tuning.edge, bottom: Tuning.edge, trailing: Tuning.edge))
            }
            .mask { softEnds }
        }
    }

    /// What scrolls out of sight fades instead of being cut through. As small as the empty space, so at rest nothing fades.
    private var softEnds: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: Self.top)
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: Tuning.edge)
        }
    }

    /// As many columns as fit. A block may be squeezed a little, for a scroll bar or a slightly smaller screen.
    private var column: GridItem {
        GridItem(.adaptive(minimum: Tuning.block * 0.9), spacing: Tuning.gap.width, alignment: .topLeading)
    }
}

/// A soft shade right behind a word, so it can be read when the panel itself is almost gone.
private struct Halo: View {
    @Environment(\.look) private var look

    var body: some View {
        Capsule()
            .fill(Color(nsColor: .windowBackgroundColor))
            .padding(EdgeInsets(top: -2, leading: -10, bottom: -2, trailing: -10))
            .blur(radius: Tuning.haloBlur)
            .opacity(look.halo)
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
            if let ask { Button(Words.permissionButton, action: ask).controlSize(.large) }
        }
        .multilineTextAlignment(.center)
        .padding(40)
    }
}
