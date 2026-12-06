import Foundation

enum SongStatus: String, Codable, CaseIterable, Identifiable {
    case idea, writing, demo, finished
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .idea: return "Idea"
        case .writing: return "Writing"
        case .demo: return "Demo"
        case .finished: return "Finished"
        }
    }

    var symbol: String {
        switch self {
        case .idea: return "lightbulb"
        case .writing: return "pencil.line"
        case .demo: return "waveform"
        case .finished: return "checkmark.seal"
        }
    }
}

enum Genre: String, Codable, CaseIterable, Identifiable {
    case pop, rock, indie, folk, country, blues, jazz, rnb, hiphop, electronic
    case metal, punk, singerSongwriter, gospel, funk, classical, ambient, musicalTheatre, lofi, other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .pop: return "Pop"
        case .rock: return "Rock"
        case .indie: return "Indie"
        case .folk: return "Folk"
        case .country: return "Country"
        case .blues: return "Blues"
        case .jazz: return "Jazz"
        case .rnb: return "R&B / Soul"
        case .hiphop: return "Hip-Hop"
        case .electronic: return "Electronic"
        case .metal: return "Metal"
        case .punk: return "Punk"
        case .singerSongwriter: return "Singer-Songwriter"
        case .gospel: return "Gospel"
        case .funk: return "Funk"
        case .classical: return "Classical"
        case .ambient: return "Ambient"
        case .musicalTheatre: return "Musical Theatre"
        case .lofi: return "Lo-fi"
        case .other: return "Other"
        }
    }

    /// Genres where parallel fifths (power chords!) are the house style.
    var toleratesParallels: Bool {
        [.rock, .metal, .punk, .blues, .indie, .electronic, .hiphop, .lofi, .funk, .ambient].contains(self)
    }

    /// Genres where dominant 7ths are colour, not obligations.
    var toleratesUnresolvedDominants: Bool {
        [.blues, .funk, .jazz, .rock, .country, .gospel, .rnb, .hiphop, .lofi].contains(self)
    }

    /// Genres where V → IV is everyday vocabulary.
    var toleratesRetrogression: Bool {
        [.rock, .blues, .country, .pop, .folk, .indie, .punk, .metal, .singerSongwriter].contains(self)
    }

    /// Genres that borrow chords freely.
    var toleratesChromaticism: Bool {
        [.jazz, .rnb, .gospel, .musicalTheatre, .lofi, .ambient, .electronic].contains(self)
    }
}

enum SectionKind: String, Codable, CaseIterable, Identifiable {
    case intro, verse, preChorus, chorus, bridge, hook, breakdown, outro, other
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .intro: return "Intro"
        case .verse: return "Verse"
        case .preChorus: return "Pre-Chorus"
        case .chorus: return "Chorus"
        case .bridge: return "Bridge"
        case .hook: return "Hook"
        case .breakdown: return "Breakdown"
        case .outro: return "Outro"
        case .other: return "Section"
        }
    }
}

struct LyricSection: Codable, Identifiable, Hashable {
    var id = UUID()
    var kind: SectionKind
    var text: String = ""
}

struct ChordEntry: Codable, Identifiable, Hashable {
    var id = UUID()
    var chord: Chord
    var voicing: Voicing?
    var beats: Int = 4
}

struct Progression: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var chords: [ChordEntry] = []
    /// Treat the last chord as moving back to the first (for resolution checks).
    var loops: Bool = true
}

enum SongTint: String, Codable, CaseIterable, Identifiable {
    case slate, sage, sand, clay, dusk, ocean, plum, moss
    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }
}
