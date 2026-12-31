import SwiftUI

/// One tap adds or removes a note.
struct WatchNoteTagRow: View {
    let tags: [String]
    @Binding var notes: String

    var body: some View {
        WrappingRows(spacing: AppTheme.Space.xs) {
            ForEach(tags, id: \.self) { WatchNoteTagChip(tag: $0, notes: $notes) }
        }
    }
}

struct WatchNoteTagChip: View {
    let tag: String
    var logo: String?
    @Binding var notes: String

    var body: some View {
        TrayChip(
            title: tag,
            logo: logo,
            isSelected: WatchNoteTag.parts(of: notes).contains(tag),
            accessibilityID: "note-\(tag)"
        ) { notes = WatchNoteTag.toggling(tag, in: notes) }
    }
}

/// What the watch means to its owner. Tags the collector makes stay for the next watch.
struct PersonalTagPicker: View {
    @EnvironmentObject private var appState: AppState
    @Binding var notes: String

    @State private var isAdding = false
    @State private var draft = ""
    @FocusState private var isDraftFocused: Bool

    private var custom: [String] { appState.preferences.customNoteTags }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            if isAdding { editor }
            WrappingRows(spacing: AppTheme.Space.xs) {
                if !isAdding {
                    TrayChip(title: "New tag", systemImage: "plus", isSelected: false, accessibilityID: "note-new") {
                        isAdding = true
                        isDraftFocused = true
                    }
                }
                ForEach(custom, id: \.self) { tag in
                    WatchNoteTagChip(tag: tag, notes: $notes)
                        .contextMenu {
                            Button("Delete tag", systemImage: "trash", role: .destructive) { delete(tag) }
                        }
                        .accessibilityAction(named: "Delete tag") { delete(tag) }
                }
                ForEach(WatchNoteTag.personal, id: \.self) { WatchNoteTagChip(tag: $0, notes: $notes) }
            }
        }
    }

    private var editor: some View {
        HStack(spacing: AppTheme.Space.sm) {
            TextField("Name your tag", text: $draft)
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .focused($isDraftFocused)
                .submitLabel(.done)
                .onSubmit(add)
                .onChange(of: draft) { _, text in
                    if text.count > WatchNoteTag.customLimit { draft = String(text.prefix(WatchNoteTag.customLimit)) }
                }
                .padding(.horizontal, AppTheme.Space.md)
                .frame(minHeight: 48)
                .background(
                    AppTheme.Color.canvas,
                    in: RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                )
                .accessibilityIdentifier("note-new-field")
            TrayChip(
                title: WatchNoteTag.cleaned(draft).isEmpty ? "Cancel" : "Add",
                isSelected: !WatchNoteTag.cleaned(draft).isEmpty,
                accessibilityID: "note-new-add",
                action: add
            )
        }
    }

    /// Saves the tag for later and picks it for this watch. A name that already exists is only picked.
    private func add() {
        let name = WatchNoteTag.cleaned(draft)
        if !name.isEmpty {
            let match = WatchNoteTag.existing(name, custom: custom)
            if match == nil { appState.addNoteTag(name) }
            let tag = match ?? name
            if !WatchNoteTag.parts(of: notes).contains(tag) { notes = WatchNoteTag.toggling(tag, in: notes) }
        }
        draft = ""
        isDraftFocused = false
        isAdding = false
    }

    private func delete(_ tag: String) {
        if WatchNoteTag.parts(of: notes).contains(tag) { notes = WatchNoteTag.toggling(tag, in: notes) }
        appState.deleteNoteTag(tag)
    }
}
