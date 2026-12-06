import Foundation

enum KeyMode: String, Codable, CaseIterable, Identifiable {
    case major, minor
    var id: String { rawValue }
    var displayName: String { self == .major ? "Major" : "Minor" }
}

struct MusicalKey: Codable, Hashable {
    var tonic: Int
    var mode: KeyMode

    init(tonic: Int, mode: KeyMode) {
        self.tonic = Note.pc(tonic)
        self.mode = mode
    }

    static let majorSteps = [0, 2, 4, 5, 7, 9, 11]
    static let minorSteps = [0, 2, 3, 5, 7, 8, 10]
    static let harmonicMinorSteps = [0, 2, 3, 5, 7, 8, 11]

    var steps: [Int] { mode == .major ? Self.majorSteps : Self.minorSteps }

    var scale: [Int] { steps.map { Note.pc(tonic + $0) } }
    var scaleSet: Set<Int> { Set(scale) }

    /// Natural minor plus the raised 7th (harmonic/melodic minor) for minor keys.
    var extendedScaleSet: Set<Int> {
        var s = scaleSet
        if mode == .minor { s.insert(Note.pc(tonic + 11)); s.insert(Note.pc(tonic + 9)) }
        return s
    }

    var parallel: MusicalKey { MusicalKey(tonic: tonic, mode: mode == .major ? .minor : .major) }
    var relative: MusicalKey {
        mode == .major ? MusicalKey(tonic: tonic + 9, mode: .minor) : MusicalKey(tonic: tonic + 3, mode: .major)
    }

    var prefersFlats: Bool {
        let majorTonic = mode == .major ? tonic : Note.pc(tonic + 3)
        return [5, 10, 3, 8, 1, 6].contains(majorTonic)
    }

    var name: String {
        Note.name(tonic, flats: prefersFlats) + (mode == .major ? " major" : " minor")
    }

    var shortName: String {
        Note.name(tonic, flats: prefersFlats) + (mode == .major ? "" : "m")
    }

    func contains(_ chord: Chord) -> Bool {
        chord.pitchClassSet.isSubset(of: scaleSet)
    }

    func containsExtended(_ chord: Chord) -> Bool {
        chord.pitchClassSet.isSubset(of: extendedScaleSet)
    }

    /// Diatonic triads (and sevenths) of the key.
    func diatonicChords(sevenths: Bool = false) -> [Chord] {
        let s = steps
        return (0..<7).map { i in
            let root = s[i]
            let third = Note.pc(s[(i + 2) % 7] - root)
            let fifth = Note.pc(s[(i + 4) % 7] - root)
            let seventh = Note.pc(s[(i + 6) % 7] - root)
            let quality: ChordQuality
            switch (third, fifth, sevenths ? seventh : -1) {
            case (4, 7, -1): quality = .major
            case (3, 7, -1): quality = .minor
            case (3, 6, -1): quality = .dim
            case (4, 8, -1): quality = .aug
            case (4, 7, 11): quality = .maj7
            case (4, 7, 10): quality = .dom7
            case (3, 7, 10): quality = .min7
            case (3, 6, 10): quality = .halfDim
            case (3, 6, 9): quality = .dim7
            default: quality = third == 4 ? .major : .minor
            }
            return Chord(root: tonic + root, quality: quality)
        }
    }

    /// Roman numeral analysis for any chord relative to this key.
    func numeral(for chord: Chord) -> String {
        let degree = Note.pc(chord.root - tonic)
        let romans = ["I", "II", "III", "IV", "V", "VI", "VII"]
        var accidental = ""
        var index = 0
        if mode == .minor && degree == 11 {
            index = 6   // leading-tone chord in minor
        } else if let i = steps.firstIndex(of: degree) {
            index = i
        } else {
            let chromatic: [Int: (Int, String)] = mode == .major
                ? [1: (1, "♭"), 3: (2, "♭"), 6: (3, "♯"), 8: (5, "♭"), 10: (6, "♭")]
                : [1: (1, "♭"), 4: (2, "♯"), 6: (3, "♯"), 9: (5, "♯")]
            if let entry = chromatic[degree] {
                index = entry.0
                accidental = entry.1
            }
        }
        var numeral = romans[index]
        if chord.quality.isMinorFamily { numeral = numeral.lowercased() }
        var result = accidental + numeral + chord.quality.numeralSuffix
        if let bass = chord.bass {
            let interval = Note.pc(bass - chord.root)
            switch interval {
            case 3, 4: result += "⁶"
            case 7: result += "⁶₄"
            default: result += "/" + Note.name(bass, flats: prefersFlats)
            }
        }
        return result
    }

    static var all: [MusicalKey] {
        KeyMode.allCases.flatMap { m in (0..<12).map { MusicalKey(tonic: $0, mode: m) } }
    }

    // Krumhansl–Schmuckler key profiles.
    private static let majorProfile: [Double] = [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88]
    private static let minorProfile: [Double] = [6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17]

    /// Estimate the key from a pitch-class weight histogram (e.g. note durations).
    static func estimate(histogram: [Double]) -> (key: MusicalKey, confidence: Double)? {
        guard histogram.count == 12, histogram.reduce(0, +) > 0 else { return nil }
        func correlation(_ a: [Double], _ b: [Double]) -> Double {
            let ma = a.reduce(0, +) / 12, mb = b.reduce(0, +) / 12
            var num = 0.0, da = 0.0, db = 0.0
            for i in 0..<12 {
                num += (a[i] - ma) * (b[i] - mb)
                da += (a[i] - ma) * (a[i] - ma)
                db += (b[i] - mb) * (b[i] - mb)
            }
            let den = (da * db).squareRoot()
            return den == 0 ? 0 : num / den
        }
        var best: (MusicalKey, Double)?
        for mode in KeyMode.allCases {
            let profile = mode == .major ? majorProfile : minorProfile
            for t in 0..<12 {
                let rotated = (0..<12).map { profile[Note.pc($0 - t)] }
                let r = correlation(histogram, rotated)
                if best == nil || r > best!.1 { best = (MusicalKey(tonic: t, mode: mode), r) }
            }
        }
        guard let best else { return nil }
        return (best.0, best.1)
    }

    /// Best key for a chord progression (weights chord tones, emphasises first/last chord roots).
    static func estimate(chords: [Chord]) -> MusicalKey? {
        guard !chords.isEmpty else { return nil }
        var h = Array(repeating: 0.0, count: 12)
        for (i, c) in chords.enumerated() {
            for p in c.pitchClasses { h[p] += 1 }
            h[c.root] += 0.5
            if i == 0 || i == chords.count - 1 { h[c.root] += 1.5 }
        }
        return estimate(histogram: h)?.key
    }
}
