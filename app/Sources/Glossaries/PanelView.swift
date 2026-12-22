import GlossariesCore
import SwiftUI

struct PanelView: View {
    let model: AppModel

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
            .modifier(Glass())
    }

    @ViewBuilder private var content: some View {
        if !model.isAllowed {
            PermissionView(ask: model.askPermission)
        } else if let glossary = model.glossary {
            GlossaryView(glossary: glossary).id(glossary.id)
        } else {
            Text(Words.noGlossaries(in: model.folder.path)).padding(40)
        }
    }
}

private struct GlossaryView: View {
    let glossary: Glossary

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(glossary.name)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(EdgeInsets(top: 16, leading: 20, bottom: 10, trailing: 48))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 9) {
                    ForEach(Array(glossary.terms.enumerated()), id: \.offset) { _, term in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(term.name)
                                .font(.system(size: 18, weight: .bold))
                            Text(term.explanation)
                                .font(.system(size: 12))
                                .foregroundStyle(.primary.opacity(0.7))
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

/// Liquid Glass where macOS has it, the standard blur before that.
private struct Glass: ViewModifier {
    /// Clear glass turns mid grey over a white page, which leaves no room for quiet text. This keeps it readable.
    private static let shade = Color(nsColor: .windowBackgroundColor).opacity(0.6)

    private let shape = RoundedRectangle(cornerRadius: 24)

    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.background(Self.shade, in: shape).glassEffect(.regular, in: shape)
        } else {
            content.background(Blur().clipShape(shape))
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
