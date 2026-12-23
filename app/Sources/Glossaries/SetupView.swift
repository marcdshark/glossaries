import GlossariesCore
import SwiftUI

/// The four steps of the first time, one at a time, in the place of a message.
struct SetupView: View {
    let model: AppModel
    private var setup: Setup { model.setup }

    var body: some View {
        VStack(spacing: 0) {
            ZStack { words.transition(.mist) }.frame(maxWidth: .infinity, maxHeight: .infinity)
            dots
        }
        .overlay(alignment: .topLeading) {
            if setup.canGoBack {
                NameButton(isOpen: false, action: model.previousStep) {
                    Image(systemName: "chevron.left").font(.system(size: 12, weight: .bold)).accessibilityLabel(Words.back)
                }
                .padding(10)
                .transition(.mist)
            }
        }
    }

    @ViewBuilder private var words: some View {
        switch setup.step {
        case _ where model.own.step == .failed:
            MessageView(title: Words.troubleTitle, text: Words.noNewFolder, button: Words.tryAgain, action: model.makeOwn, second: (Words.back, model.endOwn))
        case _ where setup.isLost: NoGlossariesView(model: model)
        case .glossaries: if setup.choice == .own { own } else { choices }
        case .key: if model.keys.isChosen, model.keys.choosing != .dictation { mode } else { PressKeyView(model: model) }
        case .permission: PermissionView(model: model)
        case .tryIt:
            if isAboutMessage {
                own
            } else if model.hasGlossaries {
                tryIt
            } else if setup.choice == .own, !isGone {
                own
            } else {
                NoGlossariesView(model: model)
            }
        case nil: EmptyView()
        }
    }

    // MARK: 1. Your glossaries

    private var choices: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text(Words.setupTitle).font(.system(size: 18, weight: .bold))
                Text(isEmptyFolder ? Words.emptyFolder : Words.setupReason).foregroundStyle(.primary.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .top, spacing: 20) {
                choice(Words.useOurs, Words.useOursReason, model.useOurs) {
                    quiet(Words.lookFirst) { NSWorkspace.shared.open(Words.repo) }
                }
                choice(Words.makeOwn, Words.makeOwnReason, model.makeOwn) { EmptyView() }
            }
            quiet(Words.haveFolder, model.chooseFolder)
        }
        .multilineTextAlignment(.center)
        .padding(EdgeInsets(top: 20, leading: 30, bottom: 0, trailing: 30))
    }

    /// You chose one, and there are no glossaries in it.
    private var isEmptyFolder: Bool { setup.choice == .folder && model.library.folder == .found && model.glossaries.isEmpty }

    private func choice(_ title: String, _ text: String, _ action: @escaping () -> Void, @ViewBuilder more: () -> some View) -> some View {
        VStack(spacing: 6) {
            Button(title, action: action).controlSize(.large)
            Text(text).font(.system(size: 12)).foregroundStyle(.primary.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
            more()
        }
        .frame(maxWidth: .infinity)
    }

    private func quiet(_ title: String, _ action: @escaping () -> Void) -> some View {
        NameButton(isOpen: false, action: action) { Text(title).font(.system(size: 12, weight: .medium)) }
    }

    /// You just copied the message, or what you copied no longer fits.
    private var isAboutMessage: Bool {
        switch model.own.step {
        case .copied, .moved: true
        default: false
        }
    }
    /// The folder for your own. The app has looked, and it is still not there.
    private var isGone: Bool { model.library.folder == .missing && model.isOutOfReach }

    /// The message for your agent. The first time you go on from here. At the end you may still be waiting for it.
    @ViewBuilder private var own: some View {
        let isFirst = setup.step == .glossaries
        let again: MessageView.Other = (Words.copyAgain, model.makeOwn)
        let first: MessageView.Other = isFirst ? (Words.next, model.nextStep) : again
        let goBack: MessageView.Other = (Words.back, model.endOwn)
        let second = isFirst ? again : nil
        if case .copied(let copy) = model.own.step {
            MessageView(title: Words.setupCopiedTitle, text: Words.setupCopied, button: first.title, action: first.action, second: second, isDone: true).id(copy)
        } else if model.own.step == .moved {
            MessageView(title: Words.movedTitle, text: Words.moved, button: again.title, action: again.action, second: isFirst ? first : goBack)
        } else if model.library.hasStrays {
            MessageView(title: Words.straysTitle, text: Words.strays, button: first.title, action: first.action, second: second)
        } else {
            MessageView(title: Words.waitingTitle, text: Words.waiting, button: first.title, action: first.action, second: second)
        }
    }

    // MARK: 2. Your key

    private var mode: some View {
        VStack(spacing: 16) {
            KeyCap(name: KeyNames.name(of: model.keys.dictation))
            Text(Words.modeTitle).font(.system(size: 18, weight: .bold))
            HStack(spacing: 10) {
                Button(Words.setupPress) { model.choose(.press) }
                Button(Words.setupHold) { model.choose(.hold) }
            }
            .controlSize(.large)
            quiet(Words.otherKey, model.chooseKey)
        }
        .padding(EdgeInsets(top: 20, leading: 30, bottom: 0, trailing: 30))
    }

    // MARK: 4. Try it

    private var tryIt: some View {
        VStack(spacing: 14) {
            Text(Words.tryTitle).font(.system(size: 18, weight: .bold))
            KeyCap(name: KeyNames.name(of: model.keys.dictation))
            Text(Words.tryIt(model.mode)).foregroundStyle(.primary.opacity(0.7))
        }
        .multilineTextAlignment(.center)
        .padding(EdgeInsets(top: 20, leading: 40, bottom: 0, trailing: 40))
    }

    private var dots: some View {
        let steps = Setup.Step.allCases, now = setup.step.flatMap(steps.firstIndex) ?? steps.count
        return HStack(spacing: 7) {
            ForEach(steps.indices, id: \.self) { Circle().fill(.primary.opacity($0 == now ? 0.7 : 0.2)).frame(width: 6, height: 6) }
        }
        .animation(.shape, value: now)
        .padding(.bottom, 14)
        .accessibilityElement()
        .accessibilityLabel(Words.step(now + 1, of: steps.count))
    }
}

/// Waits for your dictation key. If something else took the keyboard, a click makes it wait again.
private struct PressKeyView: View {
    let model: AppModel
    @State private var isLate = false

    var body: some View {
        let isWaiting = model.keys.choosing == .dictation
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                Text(Words.keyTitle).font(.system(size: 18, weight: .bold))
                Text(Words.keyReason).foregroundStyle(.primary.opacity(0.7))
            }
            ZStack {
                if isWaiting {
                    KeyCap(name: model.keys.found.map(KeyNames.name) ?? Words.keyWaiting, isWaiting: true).transition(.mist)
                } else {
                    Button(Words.keyClick, action: model.chooseKey).controlSize(.large).transition(.mist)
                }
            }
            ZStack { Text(hint).id(hint).transition(.mist) }
                .font(.system(size: 12)).foregroundStyle(.primary.opacity(0.7))
                // So nothing moves when it says something else.
                .frame(height: 48, alignment: .top)
        }
        .multilineTextAlignment(.center)
        .padding(EdgeInsets(top: 20, leading: 40, bottom: 0, trailing: 40))
        .task {
            // You came back because it heard another key than you pressed.
            if !model.keys.isChosen { try? await Task.sleep(for: Tuning.keyHelp) }
            if !Task.isCancelled { isLate = true }
        }
    }

    private var hint: String {
        if let refusal = model.keys.refusal, refusal.use == .dictation { return Words.refused(refusal.key, refusal.why) }
        return isLate ? Words.keyHelp : Words.keyHint
    }
}

/// Asks for the permission, or says that it stopped working. That can also happen long after the setup.
struct PermissionView: View {
    let model: AppModel

    var body: some View {
        let isBroken = model.setup.isBroken
        let reopen: MessageView.Other = (Words.reopen, model.reopen)
        MessageView(
            title: isBroken ? Words.brokenTitle : Words.permissionTitle,
            text: isBroken ? Words.broken : Words.permissionReason(model.keys.dictation),
            button: Words.openSystemSettings, action: model.askPermission,
            hint: isBroken ? Words.brokenHint : Words.permissionHint,
            second: isBroken || model.setup.hasAsked ? reopen : nil)
    }
}

/// A key as it looks on a keyboard.
private struct KeyCap: View {
    let name: String
    var isWaiting = false

    var body: some View {
        Text(name)
            .font(.system(size: isWaiting ? 14 : 20, weight: .semibold))
            .foregroundStyle(.primary.opacity(isWaiting ? 0.7 : 1))
            .padding(.horizontal, 18)
            .frame(minWidth: 56, minHeight: 44)
            .background(.primary.opacity(0.06), in: shape)
            .overlay { shape.strokeBorder(.primary.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: isWaiting ? [5, 4] : [])) }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 10) }
}
