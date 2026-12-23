import GlossariesCore
import SwiftUI

/// The line with the recent glossaries and search, with below it the full list, one glossary, or what search found.
struct PagesView: View {
    let model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            TopLine(model: model)
            ZStack {
                // Stays where you scrolled to, for when you close search without picking anything.
                page
                    .animation(model.showsResults ? .leave : .arrive) { $0.opacity(model.showsResults ? 0 : 1) }
                    .allowsHitTesting(!model.showsResults)
                    .accessibilityHidden(model.showsResults)
                if model.showsResults {
                    ResultsView(model: model)
                        .transition(.asymmetric(insertion: .opacity.animation(.arrive), removal: .opacity.animation(.leave)))
                }
            }
        }
    }

    private var page: some View {
        ZStack {
            switch model.page {
            case .list: ListView(model: model).transition(turn)
            case .glossary(let id):
                if let glossary = model.glossary(id) {
                    GlossaryView(glossary: glossary, picked: model.picked?.glossary.id == id ? model.picked?.term : nil)
                        .id(model.visit).transition(turn)
                }
            }
        }
        .offset(x: reduceMotion ? 0 : model.pull * Tuning.give)
        .animation(.smooth(duration: Tuning.switching), value: model.page)
        .animation(.smooth(duration: Tuning.switching), value: model.pull)
    }

    private var turn: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(.arrive).combined(with: .offset(x: reduceMotion ? 0 : model.side * Tuning.slide)),
            removal: .opacity.animation(.leave))
    }
}

extension Animation {
    /// What was there is nearly gone before the next arrives, so two texts never lie on top of each other.
    fileprivate static let leave = easeOut(duration: Tuning.switching / 4)
    fileprivate static let arrive = easeOut(duration: Tuning.switching / 2).delay(Tuning.switching / 6)
}

/// The full list, search and the recent glossaries. The open one is marked, and in the middle when there are more than fit.
struct TopLine: View {
    private static let height = 28.0
    private static let icon = 16.0
    /// The icons line up with the terms, and × has its own place on the right.
    private static let insets = EdgeInsets(top: Tuning.grab, leading: Tuning.edge - NameButton<Text>.side, bottom: 0, trailing: 48)

    /// The names fade over this distance where there are more than fit.
    private static let fade = 16.0
    let model: AppModel
    @Environment(\.look) private var look

    var body: some View {
        HStack(spacing: 0) {
            NameButton(isOpen: model.page == .list && !model.isSearching, action: model.toggleList) {
                Image(systemName: "square.grid.2x2").frame(width: Self.icon).accessibilityLabel(Words.allGlossaries)
            }
            HStack(spacing: 0) {
                NameButton(isOpen: false, rest: model.isSearching ? 1 : 0.6, action: model.toggleSearch) {
                    Image(systemName: "magnifyingglass").frame(width: Self.icon).accessibilityLabel(Words.search)
                }
                names
                    .animation(model.isSearching ? .leave : .arrive) { $0.opacity(model.isSearching ? 0 : 1) }
                    .allowsHitTesting(!model.isSearching)
                    .accessibilityHidden(model.isSearching)
            }
            // The text you type lies over this, in a window of its own.
            .background {
                Capsule().fill(.primary.opacity(model.isSearching ? 0.12 : 0)).frame(height: 24)
                    .animation(.smooth(duration: Tuning.switching), value: model.isSearching)
            }
        }
        .font(.system(size: 13, weight: .medium))
        .frame(height: Self.height)
        .padding(Self.insets)
        .opacity(look.quiet)
    }

    /// Where the text you type goes, for a panel with this frame on the screen.
    static func field(in panel: CGRect) -> CGRect {
        let left = insets.leading + 2 * (icon + 2 * NameButton<Text>.side)
        return CGRect(
            x: panel.minX + left, y: panel.maxY - insets.top - height,
            width: panel.width - left - insets.trailing - NameButton<Text>.side, height: height)
    }

    private var names: some View {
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

    private func show(_ page: Page, in reader: ScrollViewProxy) {
        if case .glossary(let id) = page { reader.scrollTo(id, anchor: .center) }
    }
}

/// What search found, best first, one line each. With where it is from on the right.
private struct ResultsView: View {
    let model: AppModel

    var body: some View {
        if model.results.isEmpty {
            Text(Words.nothingFound)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(model.results.enumerated()), id: \.element.id) { index, match in
                            ResultRow(match: match, isSelected: index == model.selected) { model.pick(match) }
                        }
                    }
                }
                .contentMargins(.horizontal, Tuning.edge - ResultRow.side, for: .scrollContent)
                .contentMargins(.top, SoftEnds.top, for: .scrollContent)
                .contentMargins(.bottom, Tuning.edge, for: .scrollContent)
                .modifier(SoftEnds())
                .onChange(of: model.query) { if let first = model.results.first { reader.scrollTo(first.id, anchor: .top) } }
                .onChange(of: model.selected) { if let match = model.selectedResult { reader.scrollTo(match.id) } }
            }
        }
    }
}

private struct ResultRow: View {
    static let side = 10.0
    let match: Finder.Match
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(match.name).font(.system(size: 15, weight: .bold)).layoutPriority(1)
            Text(match.term.map { match.glossary.terms[$0].explanation } ?? Words.glossary(of: match.glossary.terms.count))
                .foregroundStyle(.primary.opacity(0.7))
            Spacer(minLength: 0)
            Text(match.term == nil ? match.glossary.area.capitalized : match.glossary.name)
                .foregroundStyle(.secondary)
                .layoutPriority(1)
        }
        .font(.system(size: 12))
        .lineLimit(1)
        .padding(.horizontal, Self.side)
        .frame(height: 30)
        .background(.primary.opacity(isSelected ? 0.12 : isHovered ? 0.06 : 0), in: .rect(cornerRadius: 10))
        .contentShape(.rect)
        // Not a real button, which would keep you from dragging the panel by it.
        .onTapGesture(perform: action)
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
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
