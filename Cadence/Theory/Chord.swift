import Foundation

enum ChordQuality: String, Codable, CaseIterable, Identifiable, Hashable {
    case major, minor, power, dom7, maj7, min7, dim, dim7, halfDim, aug
    case sus2, sus4, add9, six, min6, dom9, maj9, min9, sevenSus4, minMaj7, min11, maj7s11, sixNine

    var id: String { rawValue }

    /// Intervals above the root (pitch classes, root first).
    var intervals: [Int] {
        switch self {
        case .major: return [0, 4, 7]
        case .minor: return [0, 3, 7]
        case .power: return [0, 7]
        case .dom7: return [0, 4, 7, 10]
        case .maj7: return [0, 4, 7, 11]
        case .min7: return [0, 3, 7, 10]
        case .dim: return [0, 3, 6]
        case .dim7: return [0, 3, 6, 9]
        case .halfDim: return [0, 3, 6, 10]
        case .aug: return [0, 4, 8]
        case .sus2: return [0, 2, 7]
        case .sus4: return [0, 5, 7]
        case .add9: return [0, 4, 7, 2]
        case .six: return [0, 4, 7, 9]
        case .min6: return [0, 3, 7, 9]
        case .dom9: return [0, 4, 7, 10, 2]
        case .maj9: return [0, 4, 7, 11, 2]
        case .min9: return [0, 3, 7, 10, 2]
        case .sevenSus4: return [0, 5, 7, 10]
        case .minMaj7: return [0, 3, 7, 11]
        case .min11: return [0, 3, 7, 10, 5]
        case .maj7s11: return [0, 4, 7, 11, 6]
        case .sixNine: return [0, 4, 7, 9, 2]
        }
    }

    /// Tones a voicing must contain. The perfect fifth may be dropped from rich chords.
    var requiredIntervals: [Int] {
        if intervals.count >= 4 { return intervals.filter { $0 != 7 } }
        return intervals
    }

    var symbol: String {
        switch self {
        case .major: return ""
        case .minor: return "m"
        case .power: return "5"
        case .dom7: return "7"
        case .maj7: return "maj7"
        case .min7: return "m7"
        case .dim: return "°"
        case .dim7: return "°7"
        case .halfDim: return "m7♭5"
        case .aug: return "+"
        case .sus2: return "sus2"
        case .sus4: return "sus4"
        case .add9: return "add9"
        case .six: return "6"
        case .min6: return "m6"
        case .dom9: return "9"
        case .maj9: return "maj9"
        case .min9: return "m9"
        case .sevenSus4: return "7sus4"
        case .minMaj7: return "m(maj7)"
        case .min11: return "m11"
        case .maj7s11: return "maj7♯11"
        case .sixNine: return "6/9"
        }
    }

    var displayName: String {
        switch self {
        case .major: return "Major"
        case .minor: return "Minor"
        case .power: return "Power (5)"
        case .dom7: return "Dominant 7"
        case .maj7: return "Major 7"
        case .min7: return "Minor 7"
        case .dim: return "Diminished"
        case .dim7: return "Diminished 7"
        case .halfDim: return "Half-diminished"
        case .aug: return "Augmented"
        case .sus2: return "Sus2"
        case .sus4: return "Sus4"
        case .add9: return "Add9"
        case .six: return "Major 6"
        case .min6: return "Minor 6"
        case .dom9: return "Dominant 9"
        case .maj9: return "Major 9"
        case .min9: return "Minor 9"
        case .sevenSus4: return "7sus4"
        case .minMaj7: return "Minor-major 7"
        case .min11: return "Minor 11"
        case .maj7s11: return "Major 7♯11 (Lydian)"
        case .sixNine: return "6/9"
        }
    }

    /// Minor-family chords get a lowercase Roman numeral.
    var isMinorFamily: Bool {
        switch self {
        case .minor, .min7, .min6, .min9, .minMaj7, .min11, .dim, .dim7, .halfDim: return true
        default: return false
        }
    }

    var isDiminished: Bool { self == .dim || self == .dim7 || self == .halfDim }

    /// Has a major third and a minor seventh – i.e. wants to resolve like a dominant.
    var isDominantSeventh: Bool { self == .dom7 || self == .dom9 }

    /// Contains a perfect fifth above the root.
    var hasPerfectFifth: Bool { intervals.contains(7) }

    /// Suffix used after a Roman numeral.
    var numeralSuffix: String {
        switch self {
        case .major, .minor: return ""
        case .dim: return "°"
        case .dim7: return "°7"
        case .halfDim: return "ø7"
        case .aug: return "+"
        case .minMaj7: return "(maj7)"
        default:
            var s = symbol
            if s.hasPrefix("m") && !s.hasPrefix("maj") { s.removeFirst() }
            return s
        }
    }

    /// Qualities offered first in pickers.
    static let common: [ChordQuality] = [.major, .minor, .dom7, .maj7, .min7, .sus2, .sus4, .add9, .power, .dim, .aug]
}

struct Chord: Codable, Hashable {
    var root: Int
    var quality: ChordQuality
    /// Optional slash bass (pitch class). nil = root position.
    var bass: Int?

    init(root: Int, quality: ChordQuality, bass: Int? = nil) {
        self.root = Note.pc(root)
        self.quality = quality
        if let bass, Note.pc(bass) != Note.pc(root) { self.bass = Note.pc(bass) } else { self.bass = nil }
    }

    var pitchClasses: [Int] {
        var pcs = quality.intervals.map { Note.pc(root + $0) }
        if let bass, !pcs.contains(bass) { pcs.append(bass) }
        return pcs
    }

    var pitchClassSet: Set<Int> { Set(pitchClasses) }

    var requiredPitchClasses: Set<Int> {
        var s = Set(quality.requiredIntervals.map { Note.pc(root + $0) })
        if let bass { s.insert(bass) }
        return s
    }

    var bassPitchClass: Int { bass ?? root }

    func name(flats: Bool = false) -> String {
        var s = Note.name(root, flats: flats) + quality.symbol
        if let bass { s += "/" + Note.name(bass, flats: flats) }
        return s
    }

    func transposed(by semitones: Int) -> Chord {
        Chord(root: root + semitones, quality: quality, bass: bass.map { $0 + semitones })
    }
}
