import SwiftUI

enum ShapesMode: String, CaseIterable, Identifiable {
    case finder, hidden
    var id: String { rawValue }
    var title: String { self == .finder ? "Chord Finder" : "Hidden Shapes" }
}

struct ShapesView: View {
    @AppStorage("defaultTuningID") private var defaultTuningID = Tuning.standard.id
    @State private var tuning: Tuning = .standard
    @State private var mode: ShapesMode = .finder
    @State private var root = 4
    @State private var quality: ChordQuality = .major
    @State private var voicings: [Voicing] = []
    @State private var hidden: [ShapeMatch] = []
    @State private var detail: ShapeDetail?
    @State private var loaded = false

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    NavigationLink {
                        TuningPickerView(selection: $tuning)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Tuning").font(.caption).foregroundStyle(.secondary)
                                Text(tuning.name).font(.headline).foregroundStyle(.primary)
                                Text(tuning.noteNames).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        .card()
                    }
                    .buttonStyle(PressableStyle())

                    Picker("Mode", selection: $mode) {
                        ForEach(ShapesMode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if mode == .finder {
                        finder
                    } else {
                        hiddenShapes
                    }
                }
                .padding(.horizontal, Theme.screenPadding)
                .padding(.bottom, 32)
            }
            .background(Theme.background)
            .navigationTitle("Shapes")
            .sheet(item: $detail) { d in
                ShapeDetailSheet(detail: d)
                    .presentationDetents([.medium, .large])
                    .presentationCornerRadius(28)
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                tuning = TuningStore.shared.tuning(id: defaultTuningID) ?? .standard
                recompute()
            }
            .onChange(of: tuning) { _, _ in recompute() }
            .onChange(of: root) { _, _ in recompute() }
            .onChange(of: quality) { _, _ in recompute() }
            .onChange(of: mode) { _, _ in recompute() }
        }
    }

    private var finder: some View {
        VStack(alignment: .leading, spacing: 14) {
            ChipRow(items: Array(0..<12), selection: $root) { Note.name($0) }
                .padding(.horizontal, -Theme.screenPadding)
            ChipRow(items: ChordQuality.allCases, selection: $quality) { q in
                q == .major ? "maj" : q.symbol
            }
            .padding(.horizontal, -Theme.screenPadding)

            let chord = Chord(root: root, quality: quality)
            HStack(alignment: .firstTextBaseline) {
                Text(chord.name()).font(.largeTitle.weight(.semibold))
                Text(quality.displayName).foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.top, 4)
            Text(chord.pitchClasses.map { Note.name($0) }.joined(separator: " · "))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if voicings.isEmpty {
                EmptyStateView(symbol: "hand.raised", title: "No playable shapes",
                               message: "This chord doesn't fit comfortably in \(tuning.name). Try a simpler quality.")
            } else {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(voicings) { v in
                        Button {
                            detail = ShapeDetail(chord: chord, voicing: v, tuning: tuning)
                        } label: {
                            ChordShapeCard(title: chord.name(), voicing: v, tuning: tuning, tags: v.tags(for: chord, tuning: tuning))
                        }
                        .buttonStyle(PressableStyle())
                        .scrollBlurFade()
                    }
                }
                .animation(Theme.spring, value: voicings)
            }
        }
    }

    private var hiddenShapes: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Chords that fall under your fingers in \(tuning.name) — open strings plus one or two fretted notes, named automatically.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(hidden) { item in
                    Button {
                        detail = ShapeDetail(chord: item.chord, voicing: item.voicing, tuning: tuning)
                    } label: {
                        ChordShapeCard(title: item.chord.name(), voicing: item.voicing, tuning: tuning,
                                       tags: item.voicing.tags(for: item.chord, tuning: tuning))
                    }
                    .buttonStyle(PressableStyle())
                    .scrollBlurFade()
                }
            }
        }
    }

    private func recompute() {
        let t = tuning, c = Chord(root: root, quality: quality), m = mode
        Task.detached(priority: .userInitiated) {
            if m == .finder {
                let result = VoicingFinder.voicings(for: c, tuning: t)
                await MainActor.run { withAnimation(Theme.spring) { voicings = result } }
            } else {
                let result = VoicingFinder.discoverShapes(in: t)
                await MainActor.run { withAnimation(Theme.spring) { hidden = result } }
            }
        }
    }
}

struct ShapeDetail: Identifiable {
    let id = UUID()
    let chord: Chord
    let voicing: Voicing
    let tuning: Tuning
}

struct ShapeDetailSheet: View {
    let detail: ShapeDetail
    @State private var player = NotePreviewPlayer()

    var body: some View {
        let notes = detail.voicing.midiNotes(in: detail.tuning)
        VStack(spacing: 18) {
            Capsule().fill(Color.primary.opacity(0.15)).frame(width: 36, height: 5).padding(.top, 8)
            VStack(spacing: 4) {
                Text(detail.chord.name()).font(.largeTitle.weight(.semibold))
                Text(detail.chord.quality.displayName).foregroundStyle(.secondary)
            }
            ChordDiagramView(voicing: detail.voicing, tuning: detail.tuning)
                .frame(width: 220, height: 220)
            HStack(spacing: 8) {
                ForEach(Array(notes.enumerated()), id: \.offset) { item in
                    VStack(spacing: 2) {
                        Text(item.element.map { Note.midiName($0) } ?? "×")
                            .font(.subheadline.weight(.medium))
                        Text(item.element.map { Note.intervalName($0 - detail.chord.root).replacingOccurrences(of: "unison/octave", with: "root") } ?? "muted")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal)
            let tags = detail.voicing.tags(for: detail.chord, tuning: detail.tuning)
            if !tags.isEmpty {
                HStack { ForEach(tags, id: \.self) { Pill(text: $0) } }
            }
            Button {
                player.toggle(strum(notes.compactMap { $0 }))
            } label: {
                Label(player.isPlaying ? "Stop" : "Hear it", systemImage: player.isPlaying ? "stop.fill" : "play.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .background(Theme.background)
    }

    private func strum(_ pitches: [Int]) -> [DetectedNote] {
        pitches.enumerated().map { i, p in
            DetectedNote(pitch: p, start: Double(i) * 0.045, duration: 1.8, velocity: 90)
        }
    }
}
