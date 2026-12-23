import GlossariesCore
import SwiftUI

/// The row of recent glossaries, with below it the full list or one glossary.
struct PagesView: View {
    let model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            RecentRow(model: model)
            ZStack {
                switch model.page {
                case .list: ListView(model: model).transition(turn)
                case .glossary(let id):
                    if let glossary = model.glossary(id) { GlossaryView(glossary: glossary).id(id).transition(turn) }
                }
            }
            .offset(x: reduceMotion ? 0 : model.pull * Tuning.give)
            .animation(.smooth(duration: Tuning.switching), value: model.page)
            .animation(.smooth(duration: Tuning.switching), value: model.pull)
        }
    }

    /// The old page is nearly gone before the new one shows, so two texts never lie on top of each other.
    private var turn: AnyTransition {
        let half = Tuning.switching / 2
        return .asymmetric(
            insertion: .opacity.animation(.easeOut(duration: half).delay(half / 3))
                .combined(with: .offset(x: reduceMotion ? 0 : model.side * Tuning.slide)),
            removal: .opacity.animation(.easeOut(duration: half / 2)))
    }
}

/// One line with the recent glossaries. The open one is marked, and in the middle when there are more than fit.
private struct RecentRow: View {
    /// The names fade over this distance where there are more than fit.
    private static let fade = 16.0
    let model: AppModel
    @Environment(\.look) private var look

    var body: some View {
        HStack(spacing: 0) {
            NameButton(isOpen: model.page == .list, action: model.toggleList) {
                Image(systemName: "square.grid.2x2").accessibilityLabel(Words.allGlossaries)
            }
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 2) {
                        ForEach(model.row) { glossary in
                            NameButton(isOpen: model.page == .glossary(glossary.id)) {
                                model.turn(to: .glossary(glossary.id))
                            } label: {
                                Text(glossary.name).fixedSize()
                            }
                        }
                    }
                }
                .contentMargins(.horizontal, Self.fade, for: .scrollContent)
                .onAppear { show(model.page, in: reader) }
                .onChange(of: model.page) { withAnimation(.smooth(duration: Tuning.switching)) { show(model.page, in: reader) } }
            }
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: Self.fade)
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: Self.fade)
                }
            }
        }
        .font(.system(size: 13, weight: .medium))
        .frame(height: 28)
        // The icon lines up with the terms, and × has its own place on the right.
        .padding(EdgeInsets(top: Tuning.grab, leading: Tuning.edge - NameButton<Text>.side, bottom: 0, trailing: 48))
        .opacity(look.quiet)
    }

    private func show(_ page: Page, in reader: ScrollViewProxy) {
        if case .glossary(let id) = page { reader.scrollTo(id, anchor: .center) }
    }
}

/// Every glossary, grouped by area. The areas stand on the left, so the eye runs down them and then to the right.
private struct ListView: View {
    let model: AppModel
    @Environment(\.look) private var look

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(areas, id: \.self) { area in
                    HStack(alignment: .top, spacing: 0) {
                        Text(area.capitalized)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .frame(width: 84, height: 24, alignment: .leading)
                            .opacity(look.quiet)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 176), spacing: 0, alignment: .leading)], spacing: 0) {
                            ForEach(model.glossaries.filter { $0.area == area }) { glossary in
                                NameButton(isOpen: .glossary(glossary.id) == model.lastPage, rest: 0.85) {
                                    model.turn(to: .glossary(glossary.id))
                                } label: {
                                    Text(glossary.name).lineLimit(1).minimumScaleFactor(0.8)
                                        .modifier(StaysInGhost(reach: Tuning.nameFrostReach))
                                }
                            }
                        }
                    }
                }
            }
            .font(.system(size: 14, weight: .medium))
            .padding(EdgeInsets(top: SoftEnds.top, leading: Tuning.edge, bottom: Tuning.edge, trailing: Tuning.edge))
        }
        .modifier(SoftEnds())
    }

    /// In the order of the folder.
    private var areas: [String] {
        model.glossaries.map(\.area).reduce(into: []) { if $0.last != $1 { $0.append($1) } }
    }
}

/// A name you can click: quiet, brighter under the mouse, marked when it is the open one.
private struct NameButton<Label: View>: View {
    static var side: Double { 8 }
    let isOpen: Bool
    /// How bright it is when nothing is going on.
    var rest = 0.6
    let action: () -> Void
    @ViewBuilder let label: Label
    @State private var isHovered = false
    @Environment(\.look) private var look

    var body: some View {
        label
            .foregroundStyle(.primary.opacity(isOpen || isHovered ? 1 : 1 - (1 - rest) * look.quiet))
            .padding(.horizontal, Self.side)
            .frame(height: 24)
            .background(.primary.opacity((isOpen ? 0.12 : isHovered ? 0.06 : 0) * look.quiet), in: .capsule)
            .contentShape(.rect)
            // Not a real button, which would keep you from dragging the panel by it.
            .onTapGesture(perform: action)
            .onHover { isHovered = $0 }
            .accessibilityAddTraits(isOpen ? [.isButton, .isSelected] : .isButton)
    }
}
