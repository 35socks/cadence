import SwiftUI
import SwiftData

struct SongDraft {
    var title = ""
    var genre: Genre = .pop
    var keyTonic = 0
    var keyMode: KeyMode = .major
    var tempo = 100
    var beatsPerBar = 4
    var tuning: Tuning = .standard
    var tint: SongTint = SongTint.allCases.randomElement() ?? .slate
    var promptText: String?
    var progression: [Chord] = []
}

struct NewSongSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage("defaultGenre") private var defaultGenre = Genre.pop.rawValue
    @AppStorage("defaultTuningID") private var defaultTuningID = Tuning.standard.id

    @State private var draft: SongDraft
    @FocusState private var titleFocused: Bool
    let onCreate: (Song) -> Void

    init(draft: SongDraft? = nil, onCreate: @escaping (Song) -> Void) {
        _draft = State(initialValue: draft ?? SongDraft())
        self.onCreate = onCreate
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Song title", text: $draft.title)
                        .font(.title3.weight(.semibold))
                        .focused($titleFocused)
                    if let prompt = draft.promptText {
                        Label(prompt, systemImage: "sparkles")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Sound") {
                    Picker("Genre", selection: $draft.genre) {
                        ForEach(Genre.allCases) { Text($0.displayName).tag($0) }
                    }
                    Picker("Key", selection: $draft.keyTonic) {
                        ForEach(0..<12, id: \.self) { pc in
                            Text(Note.name(pc, flats: MusicalKey(tonic: pc, mode: draft.keyMode).prefersFlats)).tag(pc)
                        }
                    }
                    Picker("Mode", selection: $draft.keyMode) {
                        ForEach(KeyMode.allCases) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    NavigationLink {
                        TuningPickerView(selection: $draft.tuning)
                    } label: {
                        LabeledContent("Tuning") {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(draft.tuning.name)
                                Text(draft.tuning.noteNames).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Feel") {
                    Stepper(value: $draft.tempo, in: 40...240, step: 1) {
                        LabeledContent("Tempo", value: "\(draft.tempo) BPM")
                    }
                    Picker("Time signature", selection: $draft.beatsPerBar) {
                        Text("3/4").tag(3)
                        Text("4/4").tag(4)
                        Text("5/4").tag(5)
                        Text("6/8").tag(6)
                        Text("7/8").tag(7)
                    }
                }

                Section("Colour") {
                    HStack(spacing: 12) {
                        ForEach(SongTint.allCases) { t in
                            Button {
                                withAnimation(Theme.quick) { draft.tint = t }
                            } label: {
                                Circle()
                                    .fill(t.color)
                                    .frame(width: 30, height: 30)
                                    .overlay(
                                        Circle().strokeBorder(Color.primary, lineWidth: draft.tint == t ? 2 : 0)
                                            .padding(-4)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(t.displayName)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .navigationTitle("New Song")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") { create() }.fontWeight(.semibold)
                }
            }
            .onAppear {
                if draft.progression.isEmpty {
                    draft.genre = Genre(rawValue: defaultGenre) ?? .pop
                    draft.tuning = TuningStore.shared.tuning(id: defaultTuningID) ?? .standard
                }
                titleFocused = draft.title.isEmpty
            }
        }
    }

    private func create() {
        let song = Song(title: draft.title.trimmingCharacters(in: .whitespaces),
                        genre: draft.genre,
                        key: MusicalKey(tonic: draft.keyTonic, mode: draft.keyMode),
                        tempo: draft.tempo,
                        beatsPerBar: draft.beatsPerBar,
                        tuning: draft.tuning,
                        tint: draft.tint,
                        promptText: draft.promptText)
        if !draft.progression.isEmpty {
            song.progressions = [Progression(name: "Verse", chords: draft.progression.map { ChordEntry(chord: $0) })]
        }
        context.insert(song)
        try? context.save()
        dismiss()
        onCreate(song)
    }
}
