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
    /// The icon itself lines up with the terms, not the point of space around it. × has its own place on the right.
    private static let insets = EdgeInsets(top: Tuning.aboveLine, leading: Tuning.edge - NameButton<Text>.side - 1, bottom: 0, trailing: Tuning.edge + 24)

    /// The names fade over this distance where there are more than fit.
    private static let fade = 12.0
    let model: AppModel
    @State private var width = Double(Tuning.size.width)
    @Environment(\.look) private var look
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            NameButton(isOpen: model.page == .list && !model.isSearching, action: model.toggleList) {
                Image(systemName: "square.grid.2x2").frame(width: Self.icon).accessibilityLabel(Words.allGlossaries)
            }
            HStack(spacing: 0) {
                NameButton(isOpen: false, rest: model.isSearching ? 1 : Tuning.grey, action: model.toggleSearch) {
                    Image(systemName: "magnifyingglass").frame(width: Self.icon).accessibilityLabel(Words.search)
                }
                names
                    .padding(EdgeInsets(top: 0, leading: afterIcons, bottom: 0, trailing: afterIcons / 3))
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
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
    }

    /// Less and less in a narrow panel, where the open name needs the room more. A third of it keeps the names away from ×.
    private var afterIcons: Double { max(0, min(Tuning.afterIcons, (width - Tuning.least.width) / 6)) }

    /// What to type, and what you typed as it dissolves. In between, the text lies over this in a window of its own.
    private var typed: some View {
        ZStack(alignment: .leading) {
            if model.query.isEmpty { Text(Words.searchHint).grey(isMarked: true) } else { Text(model.query) }
        }
            .lineLimit(1)
            .truncationMode(.head)
            .opacity(model.isTyping && !model.query.isEmpty ? 0 : 1)
            // At once, in the moment that window goes. What dissolves is all of this.
            .animation(nil, value: model.isTyping)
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
                HStack(spacing: Tuning.betweenNames) {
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
            // At once, because you hold the edge, or because the panel only takes shape now.
            .onChange(of: model.isMessage) { show(model.page, in: reader) }
            .onGeometryChange(for: Double.self) { $0.size.width } action: { _ in show(model.page, in: reader) }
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
                .grey()
                .multilineTextAlignment(.center)
                .padding(.horizontal, Tuning.edge)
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
                .contentMargins(.top, Tuning.belowLine, for: .scrollContent)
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
        // The explanation only comes along when enough of it fits to read something.
        ViewThatFits(in: .horizontal) {
            line {
                Text(match.term.map { match.glossary.terms[$0].explanation } ?? Words.glossary(of: match.glossary.terms.count))
                    .grey(isMarked: isSelected)
                    .frame(idealWidth: Tuning.leastExplanation * textScale)
            }
            line { EmptyView() }
        }
        .text(12)
        .lineLimit(1)
        .padding(.horizontal, Self.side)
        .frame(height: Tuning.result * textScale)
        .background(.primary.opacity(isSelected ? 0.12 : isHovered ? 0.06 : 0), in: .rect(cornerRadius: 10))
        .contentShape(.rect)
        // Not a real button, which would keep you from dragging the panel by it.
        .onTapGesture(perform: action)
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func line(@ViewBuilder explanation: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            // In big text there is less room, and then the name comes before where it is from.
            Text(match.name).text(15, .bold).layoutPriority(textScale > 1 ? 2 : 1)
            explanation()
            Spacer(minLength: 0)
            Text(match.term == nil ? match.glossary.area.capitalized : match.glossary.name)
                .grey(isMarked: isSelected)
                .layoutPriority(1)
        }
    }
}

/// Every glossary, grouped by area. The areas stand on the left, so the eye runs down them and then to the right.
private struct ListView: View {
    /// How wide the areas are, and how wide a name should be at least. In points, for text of the normal size.
    private nonisolated static let area = 84.0, name = 176.0
    let model: AppModel
    /// Big text in a narrow panel. The areas stand above their names, or there would be no room for whole words.
    @State private var isNarrow = false
    @Environment(\.look) private var look
    @Environment(\.textScale) private var textScale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tuning.gap.height) {
                if !model.isAllowed {
                    NameButton(isOpen: false, action: model.tellBroken) { Text(Words.fixKey).text(13, .medium) }
                        .padding(.leading, -NameButton<Text>.side)
                        .opacity(look.quiet)
                        .transition(.mist)
                }
                if model.ours.note != nil { NoteView(ours: model.ours).transition(.mist) }
                ForEach(areas, id: \.self) { area in
                    layout {
                        Text(area.capitalized)
                            .text(12)
                            .grey()
                            .frame(width: Self.area * textScale, height: 24 * textScale, alignment: .leading)
                            .opacity(look.quiet)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: Self.name * textScale), spacing: 0, alignment: .topLeading)], spacing: 0) {
                            // By place, so names that move dissolve here and take shape there, instead of flying across.
                            ForEach(Array(model.glossaries.filter { $0.area == area }.enumerated()), id: \.offset) { _, glossary in
                                ZStack { name(of: glossary).id(glossary.id).transition(.mist) }.transition(.mist)
                            }
                        }
                        // The name itself lines up with its area, not the mark around it.
                        .padding(.leading, isNarrow ? -NameButton<Text>.side : 0)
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
            .animation(.shape, value: model.isAllowed)
            .padding(EdgeInsets(top: Tuning.belowLine, leading: Tuning.edge, bottom: Tuning.edge, trailing: Tuning.edge))
            .modifier(ScrollBarFade(opacity: look.quiet))
        }
        .modifier(SoftEnds())
        .onGeometryChange(for: Bool.self) { [textScale] in
            // A little less than it should be is still enough.
            $0.size.width - 2 * Tuning.edge < (Self.area + 0.9 * Self.name) * textScale
        } action: { isNarrow = $0 }
    }

    private var layout: AnyLayout {
        isNarrow ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
    }

    private func name(of glossary: Glossary) -> some View {
        NameButton(isOpen: .glossary(glossary.id) == model.lastPage, rest: 0.85) {
            model.turn(to: .glossary(glossary.id))
        } label: {
            Text(glossary.name).lineLimit(2).multilineTextAlignment(.leading)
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
    var rest = Tuning.grey
    let action: () -> Void
    @ViewBuilder let label: Label
    @State private var isHovered = false
    @Environment(\.look) private var look
    @Environment(\.textScale) private var textScale

    var body: some View {
        label
            .foregroundStyle(.primary.opacity(isOpen || isHovered ? 1 : 1 - (1 - rest) * look.quiet))
            .padding(.horizontal, Self.side)
            .padding(.vertical, 3)
            // Taller only for a name on two lines.
            .frame(minHeight: 24 * textScale)
            .background(.primary.opacity((isOpen ? 0.12 : isHovered ? 0.06 : 0) * look.quiet), in: .rect(cornerRadius: 12 * textScale))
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
