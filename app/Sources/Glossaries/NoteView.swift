import GlossariesCore
import SwiftUI

/// One quiet line at the top of the full list: what is new, or what just happened.
struct NoteView: View {
    let ours: Ours
    @Environment(\.look) private var look

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let note = ours.note { line(note).id(Words.note(note)).transition(.mist) }
        }
        .opacity(look.quiet)
    }

    private func line(_ note: Ours.Note) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(Words.note(note)).foregroundStyle(.primary.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            if let button = Words.button(note) {
                NameButton(isOpen: true, action: ours.getLatest) { Text(button).fixedSize() }
            }
        }
        .font(.system(size: 13, weight: .medium))
        .frame(minHeight: 24)
        .padding(.bottom, 4)
        .accessibilityElement(children: .contain)
    }
}
