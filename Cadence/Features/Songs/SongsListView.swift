import SwiftUI
import SwiftData

enum SongSort: String, CaseIterable, Identifiable {
    case recent, created, title
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .recent: return "Recently edited"
        case .created: return "Date created"
        case .title: return "Title"
        }
    }
}

enum SongFilter: Hashable {
    case all, favorites, status(SongStatus)
    var label: String {
        switch self {
        case .all: return "All"
        case .favorites: return "Favourites"
        case .status(let s): return s.displayName
        }
    }
    static var options: [SongFilter] { [.all, .favorites] + SongStatus.allCases.map { .status($0) } }
}

struct SongsListView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Query(sort: \Song.updatedAt, order: .reverse) private var songs: [Song]

    @State private var search = ""
    @State private var filter: SongFilter = .all
    @AppStorage("songSort") private var sortRaw = SongSort.recent.rawValue
    @State private var showingNew = false

    private var sort: SongSort { SongSort(rawValue: sortRaw) ?? .recent }

    private var visible: [Song] {
        var list = songs
        switch filter {
        case .all: break
        case .favorites: list = list.filter(\.isFavorite)
        case .status(let s): list = list.filter { $0.status == s }
        }
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty {
            list = list.filter {
                $0.title.lowercased().contains(q)
                || $0.genre.displayName.lowercased().contains(q)
                || $0.sections.contains { $0.text.lowercased().contains(q) }
                || $0.tuning.name.lowercased().contains(q)
            }
        }
        switch sort {
        case .recent: list.sort { $0.updatedAt > $1.updatedAt }
        case .created: list.sort { $0.createdAt > $1.createdAt }
        case .title: list.sort { $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedAscending }
        }
        return list
    }

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.songPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if !songs.isEmpty {
                        ChipRow(items: SongFilter.options, selection: $filter) { $0.label }
                            .padding(.horizontal, -Theme.screenPadding)
                        summary
                    }

                    if songs.isEmpty {
                        EmptyStateView(symbol: "music.note",
                                       title: "No songs yet",
                                       message: "Start one from scratch, or grab today's prompt for a nudge.",
                                       actionTitle: "New Song") { showingNew = true }
                            .padding(.top, 60)
                    } else if visible.isEmpty {
                        EmptyStateView(symbol: "magnifyingglass", title: "Nothing here", message: "Try a different filter or search.")
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(visible) { song in
                                NavigationLink(value: song) {
                                    SongRow(song: song)
                                }
                                .buttonStyle(PressableStyle())
                                .contextMenu { menu(for: song) }
                                .scrollBlurFade()
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.bottom, 32)
                .animation(Theme.spring, value: visible.map(\.id))
            }
            .background(Theme.background)
            .navigationTitle("Songs")
            .searchable(text: $search, prompt: "Titles, lyrics, tunings")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Sort", selection: $sortRaw) {
                            ForEach(SongSort.allCases) { Text($0.displayName).tag($0.rawValue) }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingNew = true } label: { Image(systemName: "plus") }
                }
            }
            .navigationDestination(for: Song.self) { song in
                SongDetailView(song: song)
            }
            .sheet(isPresented: $showingNew) {
                NewSongSheet { song in
                    router.songPath.append(song)
                }
            }
        }
    }

    private var summary: some View {
        let inProgress = songs.filter { $0.status == .writing || $0.status == .demo }.count
        let finished = songs.filter { $0.status == .finished }.count
        return HStack(spacing: 10) {
            StatTile(value: "\(songs.count)", label: "Songs")
            StatTile(value: "\(inProgress)", label: "In progress")
            StatTile(value: "\(finished)", label: "Finished")
        }
    }

    @ViewBuilder
    private func menu(for song: Song) -> some View {
        Button {
            song.isFavorite.toggle()
        } label: {
            Label(song.isFavorite ? "Unfavourite" : "Favourite", systemImage: song.isFavorite ? "star.slash" : "star")
        }
        Menu {
            ForEach(SongStatus.allCases) { s in
                Button { song.status = s } label: { Label(s.displayName, systemImage: s.symbol) }
            }
        } label: {
            Label("Status", systemImage: "flag")
        }
        Button {
            duplicate(song)
        } label: {
            Label("Duplicate", systemImage: "plus.square.on.square")
        }
        Divider()
        Button(role: .destructive) {
            delete(song)
        } label: {
            Label("Delete", systemImage: "trash")
        }
    }

    private func duplicate(_ song: Song) {
        let copy = Song(title: song.displayTitle + " (copy)", genre: song.genre, key: song.key, tempo: song.tempo,
                        beatsPerBar: song.beatsPerBar, tuning: song.tuning, tint: song.tint, promptText: song.promptText)
        copy.sections = song.sections
        copy.progressions = song.progressions
        copy.notes = song.notes
        context.insert(copy)
    }

    private func delete(_ song: Song) {
        for take in song.takes { AudioStorage.delete(fileName: take.fileName) }
        withAnimation(Theme.spring) { context.delete(song) }
    }
}

struct SongRow: View {
    let song: Song

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(song.tint.color)
                .frame(width: 5)
                .padding(.vertical, 2)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(song.displayTitle)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if song.isFavorite {
                        Image(systemName: "star.fill").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Text("\(song.key.shortName) · \(song.tuning.name) · \(song.tempo) BPM")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Pill(text: song.status.displayName, symbol: song.status.symbol)
                    if !song.takes.isEmpty { Pill(text: "\(song.takes.count)", symbol: "waveform") }
                    Spacer(minLength: 0)
                    Text(song.updatedAt, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .card()
    }
}
