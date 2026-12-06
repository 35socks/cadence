import Foundation

/// A fretboard shape. One entry per string, lowest string first. -1 = muted, 0 = open.
struct Voicing: Codable, Hashable, Identifiable {
    var frets: [Int]

    var id: String { frets.map(String.init).joined(separator: ",") }

    var frettedFrets: [Int] { frets.filter { $0 > 0 } }
    var minFret: Int { frettedFrets.min() ?? 0 }
    var maxFret: Int { frettedFrets.max() ?? 0 }
    var span: Int { frettedFrets.isEmpty ? 0 : maxFret - minFret }
    var openCount: Int { frets.filter { $0 == 0 }.count }
    var muteCount: Int { frets.filter { $0 < 0 }.count }

    /// First fret shown in a diagram.
    var baseFret: Int { maxFret <= 4 ? 1 : minFret }

    var fingerCount: Int {
        let f = frettedFrets
        guard let lowest = f.min() else { return 0 }
        // One finger can barre the lowest fret, as long as no open string sits under the barre.
        if barreFret == lowest { return 1 + f.filter { $0 > lowest }.count }
        return f.count
    }

    var interiorMutes: Int {
        guard let first = frets.firstIndex(where: { $0 >= 0 }),
              let last = frets.lastIndex(where: { $0 >= 0 }) else { return 0 }
        return frets[first...last].filter { $0 < 0 }.count
    }

    /// The barre fret, if the shape uses a barre.
    var barreFret: Int? {
        let f = frettedFrets
        guard let lowest = f.min(), f.filter({ $0 == lowest }).count >= 2 else { return nil }
        guard let first = frets.firstIndex(of: lowest), let last = frets.lastIndex(of: lowest) else { return nil }
        // A barre can't have an open string under it.
        if frets[first...last].contains(0) { return nil }
        return lowest
    }

    func midiNotes(in tuning: Tuning) -> [Int?] {
        zip(tuning.strings, frets).map { open, fret in fret >= 0 ? open + fret : nil }
    }

    func soundingNotes(in tuning: Tuning) -> [Int] {
        midiNotes(in: tuning).compactMap { $0 }
    }

    var display: String {
        frets.map { $0 < 0 ? "x" : String($0) }.joined(separator: " ")
    }

    func tags(for chord: Chord?, tuning: Tuning) -> [String] {
        var t: [String] = []
        let notes = midiNotes(in: tuning)
        if openCount >= 2 && minFret >= 4 { t.append("Open strings ring") }
        if hasCluster(notes) { t.append("Close cluster") }
        if barreFret != nil && muteCount == 0 { t.append("Barre") }
        let sounding = notes.compactMap { $0 }
        if let lo = sounding.min(), let hi = sounding.max(), hi - lo >= 24 { t.append("Wide spread") }
        if let chord, let lo = sounding.min(), Note.pc(lo) != chord.root { t.append("Inversion") }
        return t
    }

    func hasCluster(_ notes: [Int?]) -> Bool {
        let s = notes.compactMap { $0 }.sorted()
        guard s.count > 1 else { return false }
        for i in 1..<s.count where (1...2).contains(s[i] - s[i - 1]) { return true }
        return false
    }

    func interestingness(in tuning: Tuning, chord: Chord?) -> Double {
        let notes = midiNotes(in: tuning)
        var score = Double(openCount) * 0.8
        if hasCluster(notes) { score += 2 }
        if openCount >= 1 && minFret >= 4 { score += 2 }
        if let chord, let lo = notes.compactMap({ $0 }).min(), Note.pc(lo) != chord.root { score += 0.5 }
        if let chord, chord.quality.intervals.count >= 4 { score += 0.7 }
        score -= Double(fingerCount) * 0.3
        score -= Double(interiorMutes) * 1.5
        return score
    }
}

struct ShapeMatch: Identifiable, Hashable {
    let chord: Chord
    let voicing: Voicing
    var id: String { voicing.id }
}

enum VoicingFinder {
    /// Playable shapes for a chord in any tuning, best first.
    static func voicings(for chord: Chord, tuning: Tuning, maxResults: Int = 18, highestFret: Int = 15) -> [Voicing] {
        let n = tuning.strings.count
        guard n >= 3 else { return [] }
        let pcs = chord.pitchClassSet
        let required = chord.requiredPitchClasses
        let bassPC = chord.bassPitchClass
        let minSounding = min(n, max(3, required.count))

        var found: [Voicing: Double] = [:]
        var current = Array(repeating: -1, count: n)

        for start in 1...max(1, highestFret - 3) {
            let window = start...(start + 3)
            let options: [[Int]] = tuning.strings.map { open in
                var o = [-1]
                if pcs.contains(Note.pc(open)) { o.append(0) }
                for f in window where pcs.contains(Note.pc(open + f)) { o.append(f) }
                return o
            }

            func dfs(_ i: Int, fretted: Int) {
                if fretted > 5 { return }
                if i == n {
                    let v = Voicing(frets: current)
                    if found[v] == nil, let s = score(v, tuning: tuning, required: required, bassPC: bassPC, minSounding: minSounding) {
                        found[v] = s
                    }
                    return
                }
                for f in options[i] {
                    current[i] = f
                    dfs(i + 1, fretted: fretted + (f > 0 ? 1 : 0))
                }
                current[i] = -1
            }
            dfs(0, fretted: 0)
        }

        let sorted = found.sorted { $0.value < $1.value }.map(\.key)
        // Keep variety: at most 3 shapes per neighbourhood of the neck.
        var perRegion: [Int: Int] = [:]
        var result: [Voicing] = []
        for v in sorted {
            let region = v.minFret / 3
            if perRegion[region, default: 0] >= 3 { continue }
            perRegion[region, default: 0] += 1
            result.append(v)
            if result.count >= maxResults { break }
        }
        return result
    }

    /// Lower is better. nil = not a valid voicing.
    private static func score(_ v: Voicing, tuning: Tuning, required: Set<Int>, bassPC: Int, minSounding: Int) -> Double? {
        let notes = v.midiNotes(in: tuning)
        let sounding = notes.compactMap { $0 }
        guard sounding.count >= minSounding else { return nil }
        guard let lowest = sounding.min(), Note.pc(lowest) == bassPC else { return nil }
        guard required.isSubset(of: Set(sounding.map { Note.pc($0) })) else { return nil }
        guard v.fingerCount <= 4, v.interiorMutes <= 1, v.span <= 3 else { return nil }

        var s = 0.0
        if !v.frettedFrets.isEmpty { s += Double(v.minFret) * 0.35 }
        s += Double(v.span) * 0.8
        s += Double(v.fingerCount) * 0.4
        s += Double(v.interiorMutes) * 2.5
        s += Double(v.muteCount) * 0.5
        s -= Double(sounding.count) * 0.6
        s -= Double(v.openCount) * 0.25
        // Muting treble strings is awkward on guitar.
        if let last = v.frets.last, last < 0 { s += 0.8 }
        return s
    }

    /// Shapes hiding in a tuning: open strings plus one or two fretted notes, named automatically.
    static func discoverShapes(in tuning: Tuning, maxFret: Int = 7, limit: Int = 40) -> [ShapeMatch] {
        let n = tuning.strings.count
        guard n >= 3 else { return [] }
        var candidates: [[Int]] = [Array(repeating: 0, count: n)]
        for i in 0..<n {
            for f in 1...maxFret {
                var s = Array(repeating: 0, count: n); s[i] = f
                candidates.append(s)
            }
        }
        for i in 0..<n {
            for j in (i + 1)..<n {
                for fi in 1...maxFret {
                    for fj in 1...maxFret where abs(fi - fj) <= 3 {
                        var s = Array(repeating: 0, count: n); s[i] = fi; s[j] = fj
                        candidates.append(s)
                    }
                }
            }
        }
        // Variants with the lowest string muted.
        candidates += candidates.compactMap { c in
            guard c[0] == 0 else { return nil }
            var m = c; m[0] = -1; return m
        }

        var best: [String: (Chord, Voicing, Double)] = [:]
        for frets in candidates {
            let v = Voicing(frets: frets)
            let sounding = v.soundingNotes(in: tuning)
            guard let lo = sounding.min() else { continue }
            let pcs = Set(sounding.map { Note.pc($0) })
            guard pcs.count >= 3, let chord = ChordRecognizer.identify(pitchClasses: pcs, bass: Note.pc(lo)) else { continue }
            let name = chord.name()
            let score = v.interestingness(in: tuning, chord: chord)
            if let existing = best[name], existing.2 >= score { continue }
            best[name] = (chord, v, score)
        }
        return best.values
            .sorted { $0.2 > $1.2 }
            .prefix(limit)
            .map { ShapeMatch(chord: $0.0, voicing: $0.1) }
    }
}

enum ChordRecognizer {
    private static let preference: [ChordQuality] = [
        .major, .minor, .power, .dom7, .maj7, .min7, .sus2, .sus4, .add9, .dim, .aug, .six, .min6,
        .sevenSus4, .dim7, .halfDim, .dom9, .maj9, .min9, .minMaj7, .min11, .maj7s11, .sixNine
    ]

    static func identify(pitchClasses pcs: Set<Int>, bass: Int) -> Chord? {
        guard pcs.count >= 2 else { return nil }
        var best: (Chord, Double)?
        let roots = [bass] + pcs.filter { $0 != bass }.sorted()
        for root in roots {
            for (rank, q) in preference.enumerated() {
                let full = Set(q.intervals.map { Note.pc(root + $0) })
                let reduced = Set(q.requiredIntervals.map { Note.pc(root + $0) })
                let exact = full == pcs
                let noFifth = q.intervals.count >= 4 && reduced == pcs
                guard exact || noFifth else { continue }
                var score = Double(rank) * 0.1
                if root != bass { score += 2 }
                if noFifth { score += 0.3 }
                if best == nil || score < best!.1 {
                    best = (Chord(root: root, quality: q, bass: root == bass ? nil : bass), score)
                }
            }
        }
        return best?.0
    }

    static func identify(voicing: Voicing, tuning: Tuning) -> Chord? {
        let s = voicing.soundingNotes(in: tuning)
        guard let lo = s.min() else { return nil }
        return identify(pitchClasses: Set(s.map { Note.pc($0) }), bass: Note.pc(lo))
    }
}
