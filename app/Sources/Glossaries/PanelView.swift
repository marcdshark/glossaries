import GlossariesCore
import SwiftUI

struct PanelView: View {
    let model: AppModel
    let onDrag: (_ isDone: Bool) -> Void

    var body: some View {
        // Two panels in one window, so a message dissolves while the glossary takes shape in its own size.
        ZStack(alignment: .topTrailing) {
            sheet(isOpen: !model.isMessage, cross: Self.inLine) { PagesView(model: model) }
                .frame(maxWidth: model.room?.width ?? .infinity, maxHeight: model.room?.height ?? .infinity)
            sheet(isOpen: model.isMessage, cross: Self.inCorner) { message }
                // At most, or it would push a smaller glossary out of the window.
                .frame(maxWidth: Tuning.messageSize.width, maxHeight: Tuning.messageSize.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .gesture(
            // An unsteady click is still a click.
            DragGesture(minimumDistance: 6, coordinateSpace: .global)
                .onChanged { _ in onDrag(false) }
                .onEnded { _ in onDrag(true) })
    }

    /// Where × goes: in the middle of the line at the top, with the cross itself on the edge of what is below it, not the space around it.
    private static let inLine = CGSize(width: Tuning.edge - 9, height: Tuning.aboveLine)
    /// A message has no such line. There it stays clear of the title.
    private static let inCorner = CGSize(width: 10, height: 10)

    private func sheet(isOpen: Bool, cross: CGSize, @ViewBuilder content: () -> some View) -> some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topTrailing) {
                Button(action: model.close) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .grey()
                        .frame(width: 28, height: 28)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .modifier(Fading())
                .accessibilityLabel(Words.close)
                .padding(.trailing, cross.width)
                .padding(.top, cross.height)
            }
            .overlay { EdgeGlow(edge: model.edge) }
            .modifier(Ghostly(appearance: isOpen ? appearance : .hidden))
            // So what dissolves stays with its panel while the window around it grows.
            .geometryGroup()
            .zIndex(isOpen ? 1 : 0)
            .allowsHitTesting(isOpen)
            .accessibilityHidden(!isOpen)
    }

    /// A message never turns into a ghost.
    private var appearance: PanelState.Appearance {
        model.isMessage && model.appearance == .ghost ? .solid : model.appearance
    }

    private var message: some View {
        ZStack { words.transition(.mist) }
    }

    @ViewBuilder private var words: some View {
        if model.setup.step != nil {
            SetupView(model: model)
        } else if let step = model.own.step {
            own(step).id(step)
        } else if model.saysBroken {
            PermissionView(model: model)
        } else if model.glossaries.isEmpty {
            NoGlossariesView(model: model)
        } else if model.isGreeting {
            MessageView(title: Words.greetingTitle, text: Words.greeting(model.keys.dictation, model.mode))
        }
    }

    /// Making your own. A second copy takes shape anew, so you see that it worked.
    @ViewBuilder private func own(_ step: OwnMaker.Step) -> some View {
        switch step {
        case .offer:
            MessageView(title: Words.ownTitle, text: Words.own, button: Words.copyMessage, action: model.makeOwn, second: (Words.back, model.endOwn))
        case .copied:
            MessageView(
                title: Words.copiedTitle, text: Words.copied, button: Words.copyAgain, action: model.makeOwn, second: (Words.back, model.endOwn), isDone: true)
        case .waiting:
            MessageView(title: Words.waitingTitle, text: Words.waiting, button: Words.copyAgain, action: model.makeOwn, second: (Words.back, model.endOwn))
        case .strays:
            MessageView(title: Words.straysTitle, text: Words.strays, button: Words.copyAgain, action: model.makeOwn, second: (Words.back, model.endOwn))
        case .moved:
            MessageView(title: Words.movedTitle, text: Words.moved, button: Words.copyAgain, action: model.makeOwn, second: (Words.back, model.endOwn))
        case .failed:
            MessageView(title: Words.troubleTitle, text: Words.noNewFolder, button: Words.tryAgain, action: model.makeOwn, second: (Words.back, model.endOwn))
        }
    }
}

struct GlossaryView: View {
    let glossary: Glossary
    /// The term you picked in search.
    let picked: Int?
    @State private var marked: Int?
    @Environment(\.look) private var look
    @Environment(\.textScale) private var textScale

    var body: some View {
        ScrollViewReader { reader in
            terms.task(id: picked) {
                guard let picked else { return marked = nil }
                reader.scrollTo(picked, anchor: .center)
                marked = picked
                try? await Task.sleep(for: .seconds(Tuning.marked))
                if !Task.isCancelled { marked = nil }
            }
        }
    }

    private var terms: some View {
        ScrollView {
            TermGrid(block: Tuning.block * textScale) {
                ForEach(Array(glossary.terms.enumerated()), id: \.offset) { index, term in
                    // A term that changes dissolves, and the new one takes shape in its place.
                    ZStack(alignment: .topLeading) { block(term, at: index).id(term).transition(.mist) }
                        .transition(.mist)
                }
            }
            .animation(.shape, value: glossary.terms)
            .padding(EdgeInsets(top: Tuning.belowLine, leading: Tuning.edge, bottom: Tuning.edge, trailing: Tuning.edge))
            .modifier(ScrollBarFade(opacity: look.quiet))
        }
        .modifier(SoftEnds())
    }

    private func block(_ term: Term, at index: Int) -> some View {
        VStack(alignment: .leading, spacing: Tuning.explanation) {
            Text(term.name)
                .text(18, .bold)
                .modifier(StaysInGhost(reach: Tuning.frostReach))
            Text(term.explanation)
                .text(12)
                .grey()
                .opacity(look.quiet)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if marked == index {
                RoundedRectangle(cornerRadius: 10)
                    .fill(.primary.opacity(Tuning.mark * look.quiet))
                    .padding(EdgeInsets(top: -6, leading: -10, bottom: -7, trailing: -10))
                    .transition(.mist(.zero))
            }
        }
    }
}

/// As many columns as fit, row by row. Unlike LazyVGrid it knows where every term is, so search can go straight to one.
private struct TermGrid: Layout {
    /// The width of one term.
    let block: Double

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? block
        return CGSize(width: width, height: frames(of: subviews, in: width).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, frames(of: subviews, in: bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(width: frame.width, height: nil))
        }
    }

    private func frames(of subviews: Subviews, in width: CGFloat) -> [CGRect] {
        let gap = Tuning.gap
        // A block may be squeezed a little, for a scroll bar or a slightly smaller screen.
        let columns = max(1, Int((width + gap.width) / (block * 0.9 + gap.width)))
        let block = (width - gap.width * CGFloat(columns - 1)) / CGFloat(columns)
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: block, height: nil)).height }
        var frames: [CGRect] = [], y = 0.0
        for start in stride(from: 0, to: heights.count, by: columns) {
            let row = heights[start..<min(start + columns, heights.count)]
            for (column, height) in row.enumerated() {
                frames.append(CGRect(x: CGFloat(column) * (block + gap.width), y: y, width: block, height: height))
            }
            y += (row.max() ?? 0) + gap.height
        }
        return frames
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
    func body(content: Content) -> some View {
        content
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: Tuning.belowLine)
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
                    // The short wait keeps it quiet when the mouse only passes by.
                    .transition(.mist(.zero, wait: 0.08))
                    .id(edge.rawValue)
            }
        }
        .allowsHitTesting(false)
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

/// There is nothing to show. Says why, and what you can do about it.
struct NoGlossariesView: View {
    let model: AppModel

    var body: some View { ZStack { words.transition(.mist) } }

    @ViewBuilder private var words: some View {
        switch (model.ours.offer, model.library.folder) {
        case (.getting, _), (.arriving, _):
            MessageView(title: Words.gettingTitle, text: Words.getting, isBusy: true)
        case (_, .unread):
            MessageView(title: Words.openingTitle, text: Words.opening)
        case (.failed(let trouble), _):
            MessageView(
                title: Words.troubleTitle, text: Words.trouble(trouble),
                button: Words.tryAgain, action: model.useOurs, second: (Words.chooseFolder, model.chooseFolder))
        case (_, .found),
             (_, .missing) where model.isFirstFolder:
            MessageView(
                title: Words.noGlossariesTitle, text: Words.noGlossaries(in: model.folder.path),
                button: Words.useOurs, action: model.useOurs, makeOwn: model.makeOwn, second: (Words.chooseFolder, model.chooseFolder))
        case (_, .missing):
            MessageView(
                title: Words.noFolderTitle, text: Words.noFolder(at: model.folder.path, why: .missing),
                button: Words.chooseFolder, action: model.chooseFolder, second: (Words.useOurs, model.useOurs))
        case (_, .refused), (_, .failed):
            MessageView(
                title: Words.noFolderTitle, text: Words.noFolder(at: model.folder.path, why: model.library.folder),
                button: Words.chooseFolder, action: model.chooseFolder)
        }
    }
}

struct MessageView: View {
    typealias Other = (title: String, action: () -> Void)
    let title: String
    let text: String
    var button: String?
    var action: () -> Void = {}
    var hint: String?
    /// Next to the first one.
    var makeOwn: (() -> Void)?
    /// A quieter one below.
    var second: Other?
    /// Its place is kept, so nothing moves when it comes.
    var isSecondLate = false
    var isBusy = false
    var isDone = false

    var body: some View {
        VStack(spacing: 14) {
            if isDone { Image(systemName: "checkmark.circle.fill").font(.system(size: 26)).foregroundStyle(.green).accessibilityHidden(true) }
            Text(title).font(.system(size: 18, weight: .bold))
            Text(text).grey()
            if isBusy { ProgressView().controlSize(.small) }
            if let button {
                HStack(spacing: 10) {
                    Button(button, action: action)
                    if let makeOwn { Button(Words.makeOwn, action: makeOwn) }
                }
                .controlSize(.large)
            }
            if let hint { Text(hint).font(.system(size: 12)).grey() }
            if let second {
                NameButton(isOpen: false, action: second.action) { Text(second.title).font(.system(size: 12, weight: .medium)) }
                    .dissolved(isSecondLate)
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
