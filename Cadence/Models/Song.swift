import Foundation
import SwiftData

@Model
final class Song {
    var id: UUID = UUID()
    var title: String = ""
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var statusRaw: String = SongStatus.idea.rawValue
    var genreRaw: String = Genre.pop.rawValue
    var keyTonic: Int = 0
    var keyModeRaw: String = KeyMode.major.rawValue
    var tempo: Int = 100
    var beatsPerBar: Int = 4
    var tuningData: Data = Data()
    var sectionsData: Data = Data()
    var progressionsData: Data = Data()
    var notes: String = ""
    var tintRaw: String = SongTint.slate.rawValue
    var isFavorite: Bool = false
    var promptText: String?

    @Relationship(deleteRule: .cascade, inverse: \Take.song)
    var takes: [Take] = []

    init(title: String,
         genre: Genre = .pop,
         key: MusicalKey = MusicalKey(tonic: 0, mode: .major),
         tempo: Int = 100,
         beatsPerBar: Int = 4,
         tuning: Tuning = .standard,
         tint: SongTint = .slate,
         promptText: String? = nil) {
        self.id = UUID()
        self.title = title
        self.createdAt = Date()
        self.updatedAt = Date()
        self.statusRaw = SongStatus.idea.rawValue
        self.genreRaw = genre.rawValue
        self.keyTonic = key.tonic
        self.keyModeRaw = key.mode.rawValue
        self.tempo = tempo
        self.beatsPerBar = beatsPerBar
        self.tuningData = (try? JSONEncoder().encode(tuning)) ?? Data()
        self.sectionsData = (try? JSONEncoder().encode([LyricSection(kind: .verse), LyricSection(kind: .chorus)])) ?? Data()
        self.progressionsData = (try? JSONEncoder().encode([Progression(name: "Verse")])) ?? Data()
        self.notes = ""
        self.tintRaw = tint.rawValue
        self.isFavorite = false
        self.promptText = promptText
    }

    // MARK: Typed accessors

    var status: SongStatus {
        get { SongStatus(rawValue: statusRaw) ?? .idea }
        set { statusRaw = newValue.rawValue; touch() }
    }

    var genre: Genre {
        get { Genre(rawValue: genreRaw) ?? .other }
        set { genreRaw = newValue.rawValue; touch() }
    }

    var key: MusicalKey {
        get { MusicalKey(tonic: keyTonic, mode: KeyMode(rawValue: keyModeRaw) ?? .major) }
        set { keyTonic = newValue.tonic; keyModeRaw = newValue.mode.rawValue; touch() }
    }

    var tint: SongTint {
        get { SongTint(rawValue: tintRaw) ?? .slate }
        set { tintRaw = newValue.rawValue; touch() }
    }

    var tuning: Tuning {
        get { (try? JSONDecoder().decode(Tuning.self, from: tuningData)) ?? .standard }
        set { tuningData = (try? JSONEncoder().encode(newValue)) ?? tuningData; touch() }
    }

    var sections: [LyricSection] {
        get { (try? JSONDecoder().decode([LyricSection].self, from: sectionsData)) ?? [] }
        set { sectionsData = (try? JSONEncoder().encode(newValue)) ?? sectionsData; touch() }
    }

    var progressions: [Progression] {
        get { (try? JSONDecoder().decode([Progression].self, from: progressionsData)) ?? [] }
        set { progressionsData = (try? JSONEncoder().encode(newValue)) ?? progressionsData; touch() }
    }

    // MARK: Derived

    var displayTitle: String { title.trimmingCharacters(in: .whitespaces).isEmpty ? "Untitled" : title }

    var wordCount: Int {
        sections.reduce(0) { total, s in
            total + s.text.split { $0.isWhitespace || $0.isNewline }.count
        }
    }

    var chordCount: Int { progressions.reduce(0) { $0 + $1.chords.count } }

    var sortedTakes: [Take] { takes.sorted { $0.createdAt > $1.createdAt } }

    func touch() { updatedAt = Date() }
}
