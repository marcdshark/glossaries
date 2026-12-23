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

    /// A message never turns into a ghost.
    private var appearance: PanelState.Appearance {
        model.isSettingUp && model.appearance == .ghost ? .solid : model.appearance
    }

    @ViewBuilder private var content: some View {
        if !model.isAllowed {
            PermissionView(ask: model.askPermission)
        } else if model.isSettingUp {
            ReadyView(keyCode: model.keyCode, mode: model.mode)
        } else if let glossary = model.glossary {
            GlossaryView(glossary: glossary).id(glossary.id)
        } else {
            Text(Words.noGlossaries(in: model.folder.path)).padding(40)
        }
    }
}

private struct GlossaryView: View {
    let glossary: Glossary
    @Environment(\.look) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(glossary.name)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .opacity(look.quiet)
                .padding(EdgeInsets(top: 16, leading: 20, bottom: 10, trailing: 48))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 9) {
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
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(EdgeInsets(top: 0, leading: 20, bottom: 20, trailing: 20))
            }
        }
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

private struct ReadyView: View {
    let keyCode: UInt16
    let mode: PanelState.Mode

    var body: some View {
        VStack(spacing: 14) {
            Text(Words.readyTitle).font(.system(size: 18, weight: .bold))
            Text(Words.ready(keyCode, mode)).foregroundStyle(.primary.opacity(0.7))
        }
        .multilineTextAlignment(.center)
        .padding(40)
    }
}

private struct PermissionView: View {
    let ask: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text(Words.permissionTitle).font(.system(size: 18, weight: .bold))
            Text(Words.permissionReason).foregroundStyle(.primary.opacity(0.7))
            Button(Words.permissionButton, action: ask).controlSize(.large)
        }
        .multilineTextAlignment(.center)
        .padding(40)
    }
}
