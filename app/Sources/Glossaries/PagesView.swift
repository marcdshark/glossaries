import GlossariesCore
import SwiftUI

/// The line with the recent glossaries and search, with below it the full list, one glossary, or what search found.
struct PagesView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            TopLine(model: model)
            // In another text size nearly everything gets another place, so all of it dissolves and takes shape again.
            ZStack { pages.environment(\.textScale, model.textSize.scale).id(model.textSize).transition(.mist) }
        }
    }

    private var pages: some View {
        ZStack {
            // Stays where you scrolled to, for when you close search without picking anything.
            page.dissolved(model.showsResults)
            if model.showsResults { ResultsView(model: model).transition(.mist) }
        }
    }

    private var page: some View {
        ZStack {
            switch model.page {
            case .list: pulled(ListView(model: model)).transition(turn)
            case .glossary(let id):
                if let glossary = model.glossary(id) {
                    pulled(GlossaryView(glossary: glossary, picked: model.picked?.glossary.id == id ? model.picked?.term : nil))
                        .id(model.visit).transition(turn)
                }
            }
        }
    }

    /// Moves along with your fingers, and already dissolves a little. The page that leaves goes on from there.
    private func pulled(_ page: some View) -> some View {
        page
            .modifier(Pull(distance: model.pull))
            .animation(model.pull == 0 ? .shape : nil, value: model.pull)
    }

    /// From the side where it stands in the row.
    private var turn: AnyTransition { .mist { [model] in CGVector(dx: model.side, dy: 0) } }
}

private struct Pull: ViewModifier {
    let distance: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .offset(x: reduceMotion ? 0 : distance * Tuning.give)
            .modifier(Mist(amount: min(abs(distance) / Tuning.swipe, 1) * Tuning.give, drift: .zero))
    }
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                    .dissolved(model.isSearching)
                    .overlay(alignment: .leading) { typed.dissolved(!model.isSearching) }
            }
            .background {
                Capsule().fill(.primary.opacity(model.isSearching ? 0.12 : 0)).frame(height: 24)
                    .animation(model.isSearching ? .shape : .leave, value: model.isSearching)
            }
        }
        .font(.system(size: 13, weight: .medium))
        .frame(height: Self.height)
        .padding(Self.insets)
        .opacity(look.quiet)
    }

    /// What to type, and what you typed as it dissolves. In between, the text lies over this in a window of its own.
    private var typed: some View {
        Text(model.query.isEmpty ? Words.searchHint : model.query)
            .foregroundStyle(model.query.isEmpty ? .secondary : .primary)
            .lineLimit(1)
            .truncationMode(.head)
            .opacity(model.isSearching && !model.query.isEmpty ? 0 : 1)
            // At once, in the moment that window goes. What dissolves is all of this.
            .animation(nil, value: model.isSearching)
            .padding(.leading, SearchField.inset)
    }

    /// Where the text you type goes, for a panel with this frame on the screen.
    static func field(in panel: CGRect) -> CGRect {
        let left = insets.leading + 2 * (icon + 2 * NameButton<Text>.side)
        return CGRect(
            x: panel.minX + left, y: panel.maxY - insets.top - height,
            width: panel.width - left - insets.trailing - NameButton<Text>.side, height: height)
    }

    /// How the names make room and move to the middle. With Reduce Motion they are there at once.
    private var sliding: Animation? { reduceMotion ? nil : .shape }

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
                        .transition(.mist)
                    }
                }
                .animation(sliding, value: model.row.map(\.id))
            }
            .contentMargins(.horizontal, Self.fade, for: .scrollContent)
            .onAppear { show(model.page, in: reader) }
            .onChange(of: model.page) { withAnimation(sliding) { show(model.page, in: reader) } }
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
/// It takes shape once. After that every letter changes it at once, because blurring each time would keep you from reading.
private struct ResultsView: View {
    let model: AppModel
    @Environment(\.look) private var look

    var body: some View {
        if model.results.isEmpty {
            Text(Words.nothingFound)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.mist)
        } else {
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(model.results.enumerated()), id: \.element.id) { index, match in
                            ResultRow(match: match, isSelected: index == model.selected) { model.pick(match) }
                        }
                    }
                    .modifier(ScrollBarFade(opacity: look.quiet))
                }
                .contentMargins(.horizontal, Tuning.edge - ResultRow.side, for: .scrollContent)
                .contentMargins(.top, SoftEnds.top, for: .scrollContent)
                .contentMargins(.bottom, Tuning.edge, for: .scrollContent)
                .modifier(SoftEnds())
                .onChange(of: model.query) {
                    // Not when you cleared it, because then these are on their way out.
                    if model.showsResults, let first = model.results.first { reader.scrollTo(first.id, anchor: .top) }
                }
                .onChange(of: model.selected) { if let match = model.selectedResult { reader.scrollTo(match.id) } }
            }
            .transition(.mist)
        }
    }
}

private struct ResultRow: View {
    static let side = 10.0
    let match: Finder.Match
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.textScale) private var textScale

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            // In big text there is less room, and then the name comes before where it is from.
            Text(match.name).text(15, .bold).layoutPriority(textScale > 1 ? 2 : 1)
            Text(match.term.map { match.glossary.terms[$0].explanation } ?? Words.glossary(of: match.glossary.terms.count))
                .foregroundStyle(.primary.opacity(0.7))
            Spacer(minLength: 0)
            Text(match.term == nil ? match.glossary.area.capitalized : match.glossary.name)
                .foregroundStyle(.secondary)
                .layoutPriority(1)
        }
        .text(12)
        .lineLimit(1)
        .padding(.horizontal, Self.side)
        .frame(height: 30 * textScale)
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
    @Environment(\.textScale) private var textScale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if model.ours.note != nil { NoteView(ours: model.ours).transition(.mist) }
                ForEach(areas, id: \.self) { area in
                    HStack(alignment: .top, spacing: 0) {
                        Text(area.capitalized)
                            .text(12)
                            .foregroundStyle(.secondary)
                            .frame(width: 84, height: 24 * textScale, alignment: .leading)
                            .opacity(look.quiet)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 176 * textScale), spacing: 0, alignment: .leading)], spacing: 0) {
                            // By place, so names that move dissolve here and take shape there, instead of flying across.
                            ForEach(Array(model.glossaries.filter { $0.area == area }.enumerated()), id: \.offset) { _, glossary in
                                ZStack { name(of: glossary).id(glossary.id).transition(.mist) }.transition(.mist)
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 0) {
                    NameButton(isOpen: false, action: model.addOrEdit) { Text(Words.addOrEdit).text(12) }
                    NameButton(isOpen: false, action: model.openSettings) { Text(Words.openSettings).text(12) }
                }
                .padding(.leading, -NameButton<Text>.side)
                .opacity(look.quiet)
            }
            .text(14, .medium)
            // Also while it is empty. Otherwise the first names spread out from the middle.
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.shape, value: model.glossaries.map(\.id))
            .animation(.shape, value: model.ours.note)
            .padding(EdgeInsets(top: SoftEnds.top, leading: Tuning.edge, bottom: Tuning.edge, trailing: Tuning.edge))
            .modifier(ScrollBarFade(opacity: look.quiet))
        }
        .modifier(SoftEnds())
    }

    private func name(of glossary: Glossary) -> some View {
        NameButton(isOpen: .glossary(glossary.id) == model.lastPage, rest: 0.85) {
            model.turn(to: .glossary(glossary.id))
        } label: {
            // Never smaller than in the normal size.
            Text(glossary.name).lineLimit(1).minimumScaleFactor(0.8 / max(textScale, 1))
                .modifier(StaysInGhost(reach: Tuning.nameFrostReach))
        }
    }

    /// In the order of the folder.
    private var areas: [String] {
        model.glossaries.map(\.area).reduce(into: []) { if $0.last != $1 { $0.append($1) } }
    }
}

/// A name you can click: quiet, brighter under the mouse, marked when it is the open one.
struct NameButton<Label: View>: View {
    static var side: Double { 8 }
    let isOpen: Bool
    /// How bright it is when nothing is going on.
    var rest = 0.6
    let action: () -> Void
    @ViewBuilder let label: Label
    @State private var isHovered = false
    @Environment(\.look) private var look
    @Environment(\.textScale) private var textScale

    var body: some View {
        label
            .foregroundStyle(.primary.opacity(isOpen || isHovered ? 1 : 1 - (1 - rest) * look.quiet))
            .padding(.horizontal, Self.side)
            .frame(height: 24 * textScale)
            .background(.primary.opacity((isOpen ? 0.12 : isHovered ? 0.06 : 0) * look.quiet), in: .capsule)
            .animation(isOpen ? .shape : .leave, value: isOpen)
            // So a name that is new in the row and marked at once stays in one piece while the row moves.
            .geometryGroup()
            .contentShape(.rect)
            // Not a real button, which would keep you from dragging the panel by it.
            .onTapGesture(perform: action)
            .onHover { isHovered = $0 }
            .accessibilityAddTraits(isOpen ? [.isButton, .isSelected] : .isButton)
    }
}
