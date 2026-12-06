import SwiftUI
import SwiftData

enum SongTab: String, CaseIterable, Identifiable {
    case overview, lyrics, chords, takes, notes
    var id: String { rawValue }
    var title: String {
        switch self {
        case .overview: return "Overview"
        case .lyrics: return "Lyrics"
        case .chords: return "Chords"
        case .takes: return "Takes"
        case .notes: return "Notes"
        }
    }
}

struct SongDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var song: Song
    @State private var tab: SongTab = .overview
    @State private var showingDetails = false
    @State private var confirmDelete = false
    @State private var autoRecord = false
    @Namespace private var tabNS

    @AppStorage("criticAttitude") private var attitudeRaw = CriticAttitude.honest.rawValue
    @AppStorage("strictMode") private var strictMode = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                hero
                Section {
                    content
                        .padding(.horizontal, Theme.screenPadding)
                        .padding(.top, 16)
                        .padding(.bottom, 40)
                        .id(tab)
                        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 12)), removal: .opacity))
                } header: {
                    tabBar
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(alignment: .top) { heroBackground }
        .background(Theme.background)
        .navigationTitle(song.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    withAnimation(Theme.quick) { song.isFavorite.toggle() }
                } label: {
                    Image(systemName: song.isFavorite ? "star.fill" : "star")
                }
                .sensoryFeedback(.impact(weight: .light), trigger: song.isFavorite)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showingDetails = true } label: { Label("Edit details", systemImage: "slider.horizontal.3") }
                    ShareLink(item: SongExporter.text(for: song), subject: Text(song.displayTitle)) {
                        Label("Share lyrics & chords", systemImage: "square.and.arrow.up")
                    }
                    Divider()
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Delete song", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showingDetails) { SongDetailsSheet(song: song) }
        .confirmationDialog("Delete \"\(song.displayTitle)\"?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete song and takes", role: .destructive) {
                for t in song.takes { AudioStorage.delete(fileName: t.fileName) }
                context.delete(song)
                dismiss()
            }
        } message: {
            Text("This can't be undone.")
        }
    }

    // MARK: Hero

    private var heroBackground: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [song.tint.color.opacity(0.42), song.tint.color.opacity(0.12), .clear],
                           startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(song.tint.color.opacity(0.35))
                .frame(width: 260, height: 260)
                .blur(radius: 70)
                .offset(x: 180, y: -40)
        }
        .frame(height: 420)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
        .animation(Theme.spring, value: song.tintRaw)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField("Untitled", text: $song.title, axis: .vertical)
                .font(.largeTitle.weight(.bold))
                .submitLabel(.done)
                .onChange(of: song.title) { _, _ in song.touch() }

            Button { showingDetails = true } label: {
                HStack(spacing: 6) {
                    Pill(text: song.key.name, symbol: "music.note")
                    Pill(text: song.tuning.name, symbol: "tuningfork")
                    Pill(text: "\(song.tempo) BPM", symbol: "metronome")
                }
            }
            .buttonStyle(PressableStyle())

            HStack(spacing: 10) {
                Menu {
                    Picker("Status", selection: $song.status) {
                        ForEach(SongStatus.allCases) { Label($0.displayName, systemImage: $0.symbol).tag($0) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: song.status.symbol)
                        Text(song.status.displayName)
                        Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(.thinMaterial, in: Capsule())
                }
                Text(song.genre.displayName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Edited \(song.updatedAt.formatted(.relative(presentation: .named)))")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, Theme.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 18)
    }

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(SongTab.allCases) { t in
                    Button {
                        withAnimation(Theme.spring) { tab = t }
                    } label: {
                        Text(t.title)
                            .font(.subheadline.weight(tab == t ? .semibold : .medium))
                            .foregroundStyle(tab == t ? Color.primary : Color.secondary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 36)
                            .background {
                                if tab == t {
                                    Capsule()
                                        .fill(Color.primary.opacity(0.09))
                                        .matchedGeometryEffect(id: "tab", in: tabNS)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.screenPadding - 6)
            .padding(.vertical, 8)
        }
        .background {
            // Blur that fades out at its bottom edge, so content dissolves under the bar instead of hitting a hard line.
            Rectangle()
                .fill(.regularMaterial)
                .mask(
                    LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.7), .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .padding(.bottom, -14)
        }
        .sensoryFeedback(.selection, trigger: tab)
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .overview:
            SongOverview(song: song, critic: critic) { target, record in
                autoRecord = record
                withAnimation(Theme.spring) { tab = target }
            }
        case .lyrics:
            LyricsEditor(song: song)
        case .chords:
            ChordsEditor(song: song, critic: critic)
        case .takes:
            TakesSection(song: song, autoStart: $autoRecord)
        case .notes:
            NotesEditor(song: song)
        }
    }

    private var critic: TheoryCritic {
        TheoryCritic(key: song.key, genre: song.genre, attitude: CriticAttitude(rawValue: attitudeRaw) ?? .honest, strict: strictMode)
    }
}

// MARK: - Overview

struct SongOverview: View {
    @Bindable var song: Song
    let critic: TheoryCritic
    let jump: (SongTab, Bool) -> Void

    var body: some View {
        let reports = song.progressions.filter { !$0.chords.isEmpty }.map { critic.review($0, tuning: song.tuning) }
        let score = reports.isEmpty ? nil : reports.map(\.score).reduce(0, +) / reports.count
        let issues = reports.flatMap(\.findings).filter { $0.severity >= .warning }.count

        VStack(alignment: .leading, spacing: 16) {
            if let prompt = song.promptText {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "sparkles").foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Written from a prompt").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        Text(prompt).font(.subheadline)
                    }
                }
                .card()
                .blurFadeIn()
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                StatTile(value: "\(song.wordCount)", label: "Words", symbol: "text.alignleft")
                StatTile(value: "\(song.sections.count)", label: "Sections", symbol: "rectangle.stack")
                StatTile(value: "\(song.chordCount)", label: "Chords", symbol: "pianokeys")
                StatTile(value: "\(song.takes.count)", label: "Takes", symbol: "waveform")
            }
            .blurFadeIn(delay: 0.04)

            Button { jump(.chords, false) } label: {
                HStack(spacing: 16) {
                    if let score {
                        ScoreRing(score: score)
                    } else {
                        Image(systemName: "graduationcap")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                            .frame(width: 64, height: 64)
                            .background(Color.primary.opacity(0.05), in: Circle())
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Theory check").font(.headline).foregroundStyle(.primary)
                        if score == nil {
                            Text("Add some chords and I'll tell you what you did wrong.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            Text(issues == 0 ? "No problems found." : "\(issues) thing\(issues == 1 ? "" : "s") to look at.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .card()
            }
            .buttonStyle(PressableStyle())
            .blurFadeIn(delay: 0.08)

            HStack(spacing: 10) {
                Button { jump(.takes, true) } label: {
                    Label("Record", systemImage: "record.circle")
                }
                .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                Button { jump(.lyrics, false) } label: {
                    Label("Lyrics", systemImage: "text.quote")
                }
                .buttonStyle(SecondaryButtonStyle(fullWidth: true))
            }
            .blurFadeIn(delay: 0.12)

            VStack(alignment: .leading, spacing: 12) {
                detailRow("Key", song.key.name)
                Divider()
                detailRow("Tuning", "\(song.tuning.name) · \(song.tuning.noteNames)")
                Divider()
                detailRow("Tempo", "\(song.tempo) BPM")
                Divider()
                detailRow("Time", song.beatsPerBar == 6 ? "6/8" : song.beatsPerBar == 7 ? "7/8" : "\(song.beatsPerBar)/4")
                Divider()
                detailRow("Genre", song.genre.displayName)
                Divider()
                detailRow("Started", song.createdAt.formatted(date: .abbreviated, time: .omitted))
            }
            .card()
            .blurFadeIn(delay: 0.16)

            if let latest = song.sortedTakes.first {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Latest take").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    TakeRow(take: latest, tempo: song.tempo, beatsPerBar: song.beatsPerBar, compact: true)
                }
                .blurFadeIn(delay: 0.2)
            }
        }
    }

    private func detailRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}

// MARK: - Notes

struct NotesEditor: View {
    @Bindable var song: Song
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Anything: arrangement ideas, references, who to send it to.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            TextEditor(text: $song.notes)
                .focused($focused)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 320)
                .padding(12)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                .onChange(of: song.notes) { _, _ in song.touch() }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = false }
            }
        }
    }
}

// MARK: - Details sheet

struct SongDetailsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var song: Song

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $song.title)
                }
                Section("Sound") {
                    Picker("Genre", selection: $song.genre) {
                        ForEach(Genre.allCases) { Text($0.displayName).tag($0) }
                    }
                    Picker("Key", selection: Binding(get: { song.key.tonic }, set: { song.key = MusicalKey(tonic: $0, mode: song.key.mode) })) {
                        ForEach(0..<12, id: \.self) { Text(Note.name($0, flats: MusicalKey(tonic: $0, mode: song.key.mode).prefersFlats)).tag($0) }
                    }
                    Picker("Mode", selection: Binding(get: { song.key.mode }, set: { song.key = MusicalKey(tonic: song.key.tonic, mode: $0) })) {
                        ForEach(KeyMode.allCases) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    NavigationLink {
                        TuningPickerView(selection: $song.tuning)
                    } label: {
                        LabeledContent("Tuning", value: song.tuning.name)
                    }
                }
                Section("Feel") {
                    Stepper(value: $song.tempo, in: 40...240) {
                        LabeledContent("Tempo", value: "\(song.tempo) BPM")
                    }
                    Picker("Time signature", selection: $song.beatsPerBar) {
                        Text("3/4").tag(3)
                        Text("4/4").tag(4)
                        Text("5/4").tag(5)
                        Text("6/8").tag(6)
                        Text("7/8").tag(7)
                    }
                }
                Section("Colour") {
                    Picker("Colour", selection: $song.tint) {
                        ForEach(SongTint.allCases) { t in
                            Label { Text(t.displayName) } icon: { Image(systemName: "circle.fill").foregroundStyle(t.color) }.tag(t)
                        }
                    }
                }
            }
            .navigationTitle("Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.fontWeight(.semibold) }
            }
        }
    }
}

enum SongExporter {
    static func text(for song: Song) -> String {
        var lines: [String] = [song.displayTitle, "\(song.key.name) · \(song.tempo) BPM · \(song.tuning.name) (\(song.tuning.noteNames))", ""]
        let flats = song.key.prefersFlats
        for p in song.progressions where !p.chords.isEmpty {
            lines.append("[\(p.name)] " + p.chords.map { $0.chord.name(flats: flats) }.joined(separator: " – "))
        }
        if !song.progressions.allSatisfy({ $0.chords.isEmpty }) { lines.append("") }
        for s in song.sections where !s.text.isEmpty {
            lines.append(s.kind.displayName.uppercased())
            lines.append(s.text)
            lines.append("")
        }
        lines.append("Written with Cadence")
        return lines.joined(separator: "\n")
    }
}
