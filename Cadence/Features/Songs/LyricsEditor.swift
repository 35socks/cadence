import SwiftUI

struct LyricsEditor: View {
    @Bindable var song: Song
    @State private var sections: [LyricSection] = []
    @State private var loaded = false
    @FocusState private var focused: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("\(song.wordCount) words · \(sections.count) sections")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                addMenu
            }

            if sections.isEmpty {
                EmptyStateView(symbol: "text.quote", title: "A blank page", message: "Add a verse or chorus to get going.")
            }

            ForEach($sections) { $section in
                SectionCard(section: $section,
                            index: sections.firstIndex(where: { $0.id == section.id }) ?? 0,
                            count: sections.count,
                            focused: $focused,
                            move: { move(section.id, by: $0) },
                            duplicate: { duplicate(section) },
                            delete: { remove(section.id) })
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }

            if !sections.isEmpty {
                addMenu
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
        }
        .animation(Theme.spring, value: sections.map(\.id))
        .onAppear {
            guard !loaded else { return }
            sections = song.sections
            loaded = true
        }
        .onChange(of: sections) { _, newValue in
            guard loaded else { return }
            song.sections = newValue
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = nil }
            }
        }
    }

    private var addMenu: some View {
        Menu {
            ForEach(SectionKind.allCases) { kind in
                Button(kind.displayName) { add(kind) }
            }
        } label: {
            Label("Add section", systemImage: "plus")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(Color.primary.opacity(0.07), in: Capsule())
        }
    }

    private func add(_ kind: SectionKind) {
        let s = LyricSection(kind: kind)
        sections.append(s)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { focused = s.id }
    }

    private func move(_ id: UUID, by offset: Int) {
        guard let i = sections.firstIndex(where: { $0.id == id }) else { return }
        let j = i + offset
        guard sections.indices.contains(j) else { return }
        sections.swapAt(i, j)
    }

    private func duplicate(_ s: LyricSection) {
        guard let i = sections.firstIndex(where: { $0.id == s.id }) else { return }
        sections.insert(LyricSection(kind: s.kind, text: s.text), at: i + 1)
    }

    private func remove(_ id: UUID) {
        sections.removeAll { $0.id == id }
    }
}

private struct SectionCard: View {
    @Binding var section: LyricSection
    let index: Int
    let count: Int
    var focused: FocusState<UUID?>.Binding
    let move: (Int) -> Void
    let duplicate: () -> Void
    let delete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Menu {
                    Picker("Section", selection: $section.kind) {
                        ForEach(SectionKind.allCases) { Text($0.displayName).tag($0) }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(section.kind.displayName.uppercased())
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(.secondary)
                }
                Spacer()
                let words = section.text.split { $0.isWhitespace || $0.isNewline }.count
                if words > 0 {
                    Text("\(words)").font(.caption).foregroundStyle(.tertiary)
                }
                Menu {
                    Button { move(-1) } label: { Label("Move up", systemImage: "arrow.up") }.disabled(index == 0)
                    Button { move(1) } label: { Label("Move down", systemImage: "arrow.down") }.disabled(index >= count - 1)
                    Button { duplicate() } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                    Divider()
                    Button(role: .destructive) { delete() } label: { Label("Delete", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
            }
            TextField("Write your \(section.kind.displayName.lowercased())…", text: $section.text, axis: .vertical)
                .font(.body)
                .lineSpacing(4)
                .lineLimit(3...)
                .focused(focused, equals: section.id)
        }
        .card()
    }
}
