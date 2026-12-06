import SwiftUI

struct ChordsEditor: View {
    @Bindable var song: Song
    let critic: TheoryCritic

    @State private var progressions: [Progression] = []
    @State private var loaded = false
    @State private var editing: ChordEditTarget?
    @State private var expandedReport: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(song.key.name) · \(song.tuning.name)").font(.subheadline.weight(.medium))
                    Text("Tap a chord to change it or pick a shape.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    progressions.append(Progression(name: nextName()))
                } label: {
                    Label("Progression", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 36)
                        .background(Color.primary.opacity(0.07), in: Capsule())
                }
                .buttonStyle(PressableStyle())
            }

            ForEach($progressions) { $p in
                progressionCard($p)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
        }
        .animation(Theme.spring, value: progressions)
        .onAppear {
            guard !loaded else { return }
            progressions = song.progressions
            loaded = true
        }
        .onChange(of: progressions) { _, newValue in
            guard loaded else { return }
            song.progressions = newValue
        }
        .sheet(item: $editing) { target in
            ChordEditSheet(target: target, key: song.key, tuning: song.tuning) { result in
                apply(result, to: target)
            }
            .presentationDetents([.large])
            .presentationCornerRadius(28)
        }
    }

    // MARK: Progression card

    private func progressionCard(_ p: Binding<Progression>) -> some View {
        let progression = p.wrappedValue
        let report = critic.review(progression, tuning: song.tuning)
        let flats = song.key.prefersFlats
        let isExpanded = expandedReport == progression.id

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                TextField("Name", text: p.name)
                    .font(.headline)
                Menu {
                    Toggle("Loops back to start", isOn: p.loops)
                    Button {
                        if let i = progressions.firstIndex(where: { $0.id == progression.id }) {
                            var copy = progression
                            copy.id = UUID()
                            copy.name += " 2"
                            copy.chords = copy.chords.map { var c = $0; c.id = UUID(); return c }
                            progressions.insert(copy, at: i + 1)
                        }
                    } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                    Menu {
                        ForEach([-2, -1, 1, 2, 5, 7], id: \.self) { step in
                            Button("\(step > 0 ? "+" : "")\(step) semitones") {
                                p.wrappedValue.chords = progression.chords.map {
                                    var c = $0
                                    c.chord = c.chord.transposed(by: step)
                                    c.voicing = nil
                                    return c
                                }
                            }
                        }
                    } label: { Label("Transpose", systemImage: "arrow.up.arrow.down") }
                    Divider()
                    Button(role: .destructive) {
                        progressions.removeAll { $0.id == progression.id }
                    } label: { Label("Delete progression", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(progression.chords.enumerated()), id: \.element.id) { item in
                        let i = item.offset
                        let entry = item.element
                        let flagged = report.findings.contains { $0.severity >= .warning && $0.chordIndices.contains(i) }
                        Button {
                            editing = ChordEditTarget(progressionID: progression.id, entryID: entry.id, entry: entry)
                        } label: {
                            VStack(spacing: 4) {
                                Text(entry.chord.name(flats: flats))
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text(song.key.numeral(for: entry.chord))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if entry.voicing != nil {
                                    Image(systemName: "hand.raised.fingers.spread")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            .padding(.horizontal, 14)
                            .frame(minWidth: 58, minHeight: 64)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(flagged ? TheoryFinding.Severity.error.color.opacity(0.7) : Color.clear, lineWidth: 1.2)
                            )
                        }
                        .buttonStyle(PressableStyle())
                    }
                    Button {
                        editing = ChordEditTarget(progressionID: progression.id, entryID: nil,
                                                  entry: ChordEntry(chord: suggestedNext(after: progression.chords.last?.chord)))
                    } label: {
                        Image(systemName: "plus")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                            .frame(width: 58, height: 64)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            )
                    }
                    .buttonStyle(PressableStyle())
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
            }

            // Quick-add diatonic chords.
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(song.key.diatonicChords(), id: \.self) { c in
                        Button {
                            p.wrappedValue.chords.append(ChordEntry(chord: c))
                        } label: {
                            Text(c.name(flats: flats))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 10)
                                .frame(minHeight: 30)
                                .background(Color.primary.opacity(0.05), in: Capsule())
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
            }

            if !progression.chords.isEmpty {
                Divider()
                Button {
                    withAnimation(Theme.spring) { expandedReport = isExpanded ? nil : progression.id }
                } label: {
                    HStack(spacing: 12) {
                        ScoreRing(score: report.score, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(report.verdict).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                            let problems = report.findings.filter { $0.severity >= .warning }.count
                            Text(problems == 0 ? "Theory check passed" : "\(problems) issue\(problems == 1 ? "" : "s")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                }
                .buttonStyle(.plain)

                if isExpanded {
                    TheoryReportView(report: report, onFixKey: fixKeyAction(report))
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
        .card()
    }

    // MARK: Helpers

    private func fixKeyAction(_ report: TheoryReport) -> (() -> Void)? {
        guard let key = report.estimatedKey else { return nil }
        let target = song
        return { target.key = key }
    }

    private func nextName() -> String {
        let names = ["Verse", "Chorus", "Pre-Chorus", "Bridge", "Intro", "Outro"]
        let used = Set(progressions.map(\.name))
        return names.first { !used.contains($0) } ?? "Progression \(progressions.count + 1)"
    }

    private func suggestedNext(after chord: Chord?) -> Chord {
        let diatonic = song.key.diatonicChords()
        guard let chord else { return diatonic[0] }
        // Common-practice tendencies: I→IV/V, ii→V, IV→V/I, V→I, vi→ii/IV, iii→vi.
        let degree = Note.pc(chord.root - song.key.tonic)
        let next: [Int: Int] = song.key.mode == .major
            ? [0: 3, 2: 4, 4: 5, 5: 4, 7: 0, 9: 1, 11: 0]
            : [0: 5, 2: 4, 3: 5, 5: 4, 7: 0, 8: 3, 10: 2]
        let idx = next[degree] ?? 0
        return diatonic[min(idx, diatonic.count - 1)]
    }

    private func apply(_ result: ChordEditResult, to target: ChordEditTarget) {
        guard let pi = progressions.firstIndex(where: { $0.id == target.progressionID }) else { return }
        switch result {
        case .save(let entry):
            if let id = target.entryID, let ci = progressions[pi].chords.firstIndex(where: { $0.id == id }) {
                progressions[pi].chords[ci] = entry
            } else {
                progressions[pi].chords.append(entry)
            }
        case .delete:
            if let id = target.entryID { progressions[pi].chords.removeAll { $0.id == id } }
        case .moveLeft, .moveRight:
            guard let id = target.entryID, let ci = progressions[pi].chords.firstIndex(where: { $0.id == id }) else { return }
            let j = ci + (result == .moveLeft ? -1 : 1)
            guard progressions[pi].chords.indices.contains(j) else { return }
            progressions[pi].chords.swapAt(ci, j)
        }
    }
}

struct ChordEditTarget: Identifiable {
    let id = UUID()
    let progressionID: UUID
    let entryID: UUID?
    let entry: ChordEntry
}

enum ChordEditResult: Equatable {
    case save(ChordEntry), delete, moveLeft, moveRight
}

// MARK: - Chord edit sheet

struct ChordEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    let target: ChordEditTarget
    let key: MusicalKey
    let tuning: Tuning
    let onDone: (ChordEditResult) -> Void

    @State private var root: Int
    @State private var quality: ChordQuality
    @State private var bass: Int?
    @State private var voicing: Voicing?
    @State private var shapes: [Voicing] = []
    @State private var player = NotePreviewPlayer()

    init(target: ChordEditTarget, key: MusicalKey, tuning: Tuning, onDone: @escaping (ChordEditResult) -> Void) {
        self.target = target
        self.key = key
        self.tuning = tuning
        self.onDone = onDone
        _root = State(initialValue: target.entry.chord.root)
        _quality = State(initialValue: target.entry.chord.quality)
        _bass = State(initialValue: target.entry.chord.bass)
        _voicing = State(initialValue: target.entry.voicing)
    }

    private var chord: Chord { Chord(root: root, quality: quality, bass: bass) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(chord.name(flats: key.prefersFlats)).font(.system(size: 44, weight: .bold))
                                .contentTransition(.opacity)
                            Spacer()
                            Text(key.numeral(for: chord)).font(.title2.weight(.medium)).foregroundStyle(.secondary)
                        }
                        Text(key.contains(chord) || key.containsExtended(chord) ? "In \(key.name)" : "Outside \(key.name)")
                            .font(.subheadline)
                            .foregroundStyle(key.containsExtended(chord) ? Color.secondary : TheoryFinding.Severity.warning.color)
                    }
                    .padding(.horizontal, Theme.screenPadding)

                    label("Root")
                    ChipRow(items: Array(0..<12), selection: $root) { Note.name($0, flats: key.prefersFlats) }
                    label("Quality")
                    ChipRow(items: ChordQuality.allCases, selection: $quality) { $0 == .major ? "maj" : $0.symbol }
                    label("Bass note")
                    ChipRow(items: [-1] + Array(0..<12), selection: Binding(get: { bass ?? -1 }, set: { bass = $0 < 0 ? nil : $0 })) {
                        $0 < 0 ? "Root" : "/" + Note.name($0, flats: key.prefersFlats)
                    }

                    HStack {
                        label("Shapes in \(tuning.name)")
                        Spacer()
                        if voicing != nil {
                            Button("Clear") { withAnimation(Theme.quick) { voicing = nil } }
                                .font(.subheadline)
                                .padding(.trailing, Theme.screenPadding)
                        }
                    }
                    if shapes.isEmpty {
                        Text("No comfortable shapes for this chord in this tuning.")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .padding(.horizontal, Theme.screenPadding)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(shapes) { v in
                                    Button {
                                        withAnimation(Theme.quick) { voicing = (voicing == v) ? nil : v }
                                        player.play(v.soundingNotes(in: tuning).enumerated().map { i, p in
                                            DetectedNote(pitch: p, start: Double(i) * 0.04, duration: 1.4, velocity: 85)
                                        })
                                    } label: {
                                        ChordShapeCard(title: chord.name(flats: key.prefersFlats), voicing: v, tuning: tuning,
                                                       tags: v.tags(for: chord, tuning: tuning), selected: voicing == v)
                                            .frame(width: 150)
                                    }
                                    .buttonStyle(PressableStyle())
                                }
                            }
                            .padding(.horizontal, Theme.screenPadding)
                        }
                        .scrollClipDisabled()
                        Text("Pick a shape and the theory check will test your actual voice leading.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, Theme.screenPadding)
                    }

                    if target.entryID != nil {
                        HStack(spacing: 10) {
                            Button { finish(.moveLeft) } label: { Label("Earlier", systemImage: "arrow.left") }
                                .buttonStyle(SecondaryButtonStyle(fullWidth: true))
                            Button { finish(.moveRight) } label: { Label("Later", systemImage: "arrow.right") }
                                .buttonStyle(SecondaryButtonStyle(fullWidth: true))
                        }
                        .padding(.horizontal, Theme.screenPadding)
                        Button(role: .destructive) { finish(.delete) } label: {
                            Text("Remove chord")
                                .foregroundStyle(TheoryFinding.Severity.error.color)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SecondaryButtonStyle(fullWidth: true))
                        .padding(.horizontal, Theme.screenPadding)
                    }
                }
                .padding(.vertical, 16)
            }
            .background(Theme.background)
            .navigationTitle(target.entryID == nil ? "Add Chord" : "Edit Chord")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(target.entryID == nil ? "Add" : "Save") {
                        var e = target.entry
                        e.chord = chord
                        e.voicing = voicing
                        finish(.save(e))
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear { refreshShapes(keepVoicing: true) }
            .onChange(of: root) { _, _ in refreshShapes(keepVoicing: false) }
            .onChange(of: quality) { _, _ in refreshShapes(keepVoicing: false) }
            .onChange(of: bass) { _, _ in refreshShapes(keepVoicing: false) }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .tracking(0.6)
            .foregroundStyle(.secondary)
            .padding(.horizontal, Theme.screenPadding)
    }

    private func refreshShapes(keepVoicing: Bool) {
        if !keepVoicing { voicing = nil }
        let c = chord, t = tuning
        Task.detached(priority: .userInitiated) {
            let result = VoicingFinder.voicings(for: c, tuning: t, maxResults: 12)
            await MainActor.run { withAnimation(Theme.quick) { shapes = result } }
        }
    }

    private func finish(_ result: ChordEditResult) {
        player.stop()
        onDone(result)
        dismiss()
    }
}

// MARK: - Theory report

struct TheoryReportView: View {
    let report: TheoryReport
    var onFixKey: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(report.findings) { f in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: f.severity.symbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(f.severity.color)
                        .frame(width: 20)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(f.title).font(.subheadline.weight(.semibold))
                        if let quip = f.quip {
                            Text(quip)
                                .font(.subheadline.italic())
                                .foregroundStyle(f.severity.color)
                        }
                        Text(f.detail).font(.footnote).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let fix = f.fix {
                            Label(fix, systemImage: "wrench.adjustable")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.primary)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(f.severity.color.opacity(f.severity == .info ? 0.06 : 0.09), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            if let onFixKey, report.findings.contains(where: { $0.title.hasPrefix("This sounds like") }) {
                Button("Change song key", action: onFixKey)
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
    }
}
